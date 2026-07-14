; ==============================================================================
; L2Remote.ahk
; ==============================================================================
#Requires AutoHotkey v2.0 64-bit
#SingleInstance Force

; Подключаем библиотеку
#Include "IbInputSimulator.ahk"

; ==============================================================================
; НАСТРОЙКИ
; ==============================================================================
const_InitDrive      := "Logitech"   ; Драйвер
const_KeyLHold       := "F1"         ; Удержание ЛКМ
const_KeyRHold       := "F2"         ; Удержание ПКМ
const_KeyLClick      := "F3"         ; Клик и повторный клик при удержании
const_KeyFarm        := "F4"         ; Z (Автофарм)
const_KeyPaste       := "F5"         ; Paste
const_KeyWrite       := "F6"         ; Посимвольный ввод текста
const_KeyEnter       := "F7"         ; Enter
const_LClickInterval := 150           ; Интервал повторных кликов, мс
const_PanelPadding        := 5        ; Отступ текста от краёв панели, px
const_MiniControlWidth    := 18

; --- ГРУППА ОКОН (L2.exe и L2.bin) ---
GroupAdd "L2Group", "ahk_exe L2.exe"
GroupAdd "L2Group", "ahk_exe L2.bin"
const_TargetExe := "ahk_group L2Group"
; -------------------------------------

const_GuiTitle      := "L2Remote"

; ==============================================================================
; 1. СИСТЕМНЫЙ СТАРТ
; ==============================================================================
if !A_IsAdmin {
    try {
        Run(Format('*RunAs "{1}"', A_ScriptFullPath))
    } catch as e {
        errorMessage := (e is Error) ? e.Message : e
        MsgBox("Не удалось перезапустить скрипт с правами администратора.`n`n" . errorMessage, const_GuiTitle, "Iconx")
    }
    ExitApp
}
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")

; ==============================================================================
; 2. ДРАЙВЕР
; ==============================================================================
try {
    IbSendInit(const_InitDrive, 1)
} catch as e {
    errorMessage := (e is Error) ? e.Message : e
    MsgBox("Ошибка инициализации драйвера [" . const_InitDrive . "]: " . errorMessage, const_GuiTitle, "Iconx")
    ExitApp
}
OnExit(CleanupOnExit)

; ==============================================================================
; 3. ИНТЕРФЕЙС
; ==============================================================================
isRMBHeld := false
isLMBHeld := false
isLClickHeld := false
isMiniMode := false
panelWidth := 0
panelHeight := 0
panelControlWidth := 0
panelControlHeight := 0

; Легенда кнопок. Ширина панели рассчитывается по содержимому.
const_Legend := "F1:LHold | F2:RHold | F3:LClick | F4:Farm | F5:Paste | F6:Write | F7:Enter"

myGui := Gui("+AlwaysOnTop +ToolWindow -Caption +Border", const_GuiTitle)
myGui.SetFont("s9 w600", "Segoe UI")
myGui.BackColor := "181818"
myGui.MarginX := const_PanelPadding
myGui.MarginY := const_PanelPadding

; Center = центр по горизонтали, 0x200 = центр по вертикали.
; -Wrap здесь не используется: для STATIC он заменяет стиль SS_CENTER.
txtStatus := myGui.Add("Text", "cWhite Center 0x200", const_Legend)

txtStatus.OnEvent("Click", (*) => PostMessage(0xA1, 2, 0, , "ahk_id " . myGui.Hwnd))
txtStatus.OnEvent("ContextMenu", ToggleMiniMode)

myGui.Show("AutoSize NoActivate x0 y0")
txtStatus.GetPos(,, &panelControlWidth, &panelControlHeight)
myGui.GetClientPos(,, &panelWidth, &panelHeight)
SetTimer(SafetyCheck, 200)

; ==============================================================================
; 4. ГОРЯЧИЕ КЛАВИШИ
; ==============================================================================
HotIf (*) => WinActive(const_TargetExe)
    Hotkey("*" . const_KeyLHold, StartLHold)
    Hotkey("*" . const_KeyLHold . " Up", StopLHold)
    Hotkey("*" . const_KeyRHold, StartRHold)
    Hotkey("*" . const_KeyRHold . " Up", StopRHold)
    Hotkey("*" . const_KeyFarm, DoToggleFarm)
    Hotkey(const_KeyPaste, DoPasteInput)
    Hotkey(const_KeyWrite, DoWriteClipboard)
    Hotkey(const_KeyEnter, DoSendEnter)
    Hotkey("$*" . const_KeyLClick, StartLClick)
    Hotkey("$*" . const_KeyLClick . " Up", StopLClick)
HotIf 

; Логика Exit (Esc) полностью удалена.
; Закрывать скрипт через Tray Icon (ПКМ по значку H возле часов -> Exit).

; ==============================================================================
; ЛОГИКА МЫШИ
; ==============================================================================
StartLHold(*) {
    global isLMBHeld, const_TargetExe
    if isLMBHeld
        return
    if WinActive(const_TargetExe) {
        StopLClick()
        isLMBHeld := true
        IbClick("Left Down")
        UpdateStatus("L-HOLD", "c00FFFF")
    }
}

StopLHold(*) {
    global isLMBHeld
    if isLMBHeld {
        IbClick("Left Up")
        isLMBHeld := false
        ResetStatus()
    }
}

StartRHold(*) {
    global isRMBHeld, const_TargetExe
    if isRMBHeld
        return
    if WinActive(const_TargetExe) {
        StopLClick()
        isRMBHeld := true
        IbClick("Right Down")
        UpdateStatus("R-HOLD", "cRed")
    }
}

StopRHold(*) {
    global isRMBHeld
    if isRMBHeld {
        IbClick("Right Up")
        isRMBHeld := false
        ResetStatus()
    }
}

ReleaseAllMouse() {
    global isRMBHeld, isLMBHeld
    if isRMBHeld {
        IbClick("Right Up")
        isRMBHeld := false
    }
    if isLMBHeld {
        IbClick("Left Up")
        isLMBHeld := false
    }
    ResetStatus()
}

; ==============================================================================
; ЛОГИКА КЛАВИАТУРЫ
; ==============================================================================
DoToggleFarm(*) {
    if !WinActive(const_TargetExe)
        return
    StopLClick()
    ShowStatus("FARM [ Z ]", "cLime", 300)
    IbSend("{z down}")
    Sleep(50)
    IbSend("{z up}")
}

DoPasteInput(*) {
    StopLClick()
    if (isRMBHeld || isLMBHeld)
        ReleaseAllMouse()
    if (A_Clipboard == "") {
        ShowStatus("Clip Empty!", "cRed", 1000)
        return
    }
    ShowStatus("Pasting...", "cYellow", 500)
    IbSend("^v")
}

DoWriteClipboard(*) {
    StopLClick()
    if (isRMBHeld || isLMBHeld)
        ReleaseAllMouse()
    if (A_Clipboard == "") {
        ShowStatus("Clip Empty!", "cRed", 1000)
        return
    }
    ShowStatus("Writing...", "cFuchsia")
    Loop Parse, A_Clipboard {
        if !WinActive(const_TargetExe)
            break
        if (A_LoopField = "`n")
            IbSend("{Enter}")
        else if (A_LoopField = "`r")
            continue
        else
            IbSend("{Raw}" . A_LoopField)
        Sleep(40)
    }
    SetTimer(ResetStatus, -500)
}

DoSendEnter(*) {
    if !WinActive(const_TargetExe)
        return
    StopLClick()
    ShowStatus("ENTER", "cLime", 300)
    IbSend("{Enter}")
}

StartLClick(*) {
    global isLClickHeld, isRMBHeld, isLMBHeld, const_LClickInterval, const_TargetExe
    if isLClickHeld || !WinActive(const_TargetExe)
        return

    if (isRMBHeld || isLMBHeld)
        ReleaseAllMouse()
    isLClickHeld := true
    LClickAtPoint()
    SetTimer(LClickAtPoint, const_LClickInterval)
    ShowStatus("L-CLICK", "cYellow")
}

StopLClick(*) {
    global isLClickHeld
    if !isLClickHeld
        return
    isLClickHeld := false
    SetTimer(LClickAtPoint, 0)
    ResetStatus()
}

LClickAtPoint() {
    global isLClickHeld, const_TargetExe
    if !isLClickHeld || !WinActive(const_TargetExe) {
        StopLClick()
        return
    }
    ; Пустые X/Y означают: кликнуть там, где сейчас находится курсор.
    IbMouseClick("Left")
}

; ==============================================================================
; GUI И СТАТУС
; ==============================================================================
ToggleMiniMode(*) {
    global isMiniMode, panelWidth, panelHeight, panelControlWidth, panelControlHeight
    global const_PanelPadding, const_MiniControlWidth
    isMiniMode := !isMiniMode
    if (isMiniMode) {
        miniPanelWidth := const_MiniControlWidth + const_PanelPadding * 2
        miniPanelHeight := panelHeight
        miniControlHeight := panelHeight - const_PanelPadding * 2
        txtStatus.Move(const_PanelPadding, const_PanelPadding, const_MiniControlWidth, miniControlHeight)
        myGui.Show("w" . miniPanelWidth . " h" . miniPanelHeight . " NoActivate")
        txtStatus.Opt("cWhite Center 0x200")
        txtStatus.Text := "+"
        txtStatus.Redraw()
    } else {
        txtStatus.Move(const_PanelPadding, const_PanelPadding, panelControlWidth, panelControlHeight)
        myGui.Show("w" . panelWidth . " h" . panelHeight . " NoActivate")
        ResetStatus()
    }
}

ShowStatus(text, colorOpt, resetAfter := 0) {
    SetTimer(ResetStatus, 0)
    UpdateStatus(text, colorOpt)
    if (resetAfter > 0)
        SetTimer(ResetStatus, -resetAfter)
}

UpdateStatus(text, colorOpt) {
    txtStatus.Opt(colorOpt)
    if (!isMiniMode)
        txtStatus.Text := text
}

ResetStatus() {
    global isRMBHeld, isLMBHeld, isLClickHeld, isMiniMode
    if (isRMBHeld) {
        txtStatus.Opt("cRed")
        if (!isMiniMode) txtStatus.Text := "[ RMB HOLD ]"
        return
    }
    if (isLMBHeld) {
        txtStatus.Opt("c00FFFF")
        if (!isMiniMode) txtStatus.Text := "[ LMB HOLD ]"
        return
    }
    if (isLClickHeld) {
        txtStatus.Opt("cYellow")
        if (!isMiniMode) txtStatus.Text := "[ L-CLICK ]"
        return
    }
    txtStatus.Opt("cWhite")
    if (isMiniMode)
        txtStatus.Text := "+"
    else
        txtStatus.Text := const_Legend
}

SafetyCheck() {
    global isRMBHeld, isLMBHeld, isLClickHeld
    if !WinActive(const_TargetExe) {
        if isLClickHeld
            StopLClick()
        if (isRMBHeld || isLMBHeld) {
            ReleaseAllMouse()
            ShowStatus("Safety Rel", "cFuchsia", 1000)
        }
    }
}

CleanupOnExit(*) {
    global isRMBHeld, isLMBHeld, isLClickHeld
    SetTimer(SafetyCheck, 0)
    if isLClickHeld
        StopLClick()
    if (isRMBHeld || isLMBHeld)
        ReleaseAllMouse()
    try IbSendDestroy()
}
