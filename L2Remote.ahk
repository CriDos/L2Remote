; ==============================================================================
; L2Remote_v7_NoEscExit.ahk
; ==============================================================================
#Requires AutoHotkey v2.0 64-bit
#SingleInstance Force

; Подключаем библиотеку
#Include "IbInputSimulator.ahk"

; ==============================================================================
; НАСТРОЙКИ
; ==============================================================================
const_InitDrive     := "Logitech"    ; Драйвер
const_KeyLClick     := "F1"          ; Удержание ЛКМ
const_KeyRHold      := "F2"          ; Удержание ПКМ
const_KeyFarm       := "F3"          ; Z (Автофарм)
const_KeyPaste      := "F4"          ; Paste
const_KeyType       := "F5"          ; Type
const_KeyEnter      := "F6"          ; Enter

; --- ГРУППА ОКОН (L2.exe и L2.bin) ---
GroupAdd "L2Group", "ahk_exe L2.exe"
GroupAdd "L2Group", "ahk_exe L2.bin"
const_TargetExe     := "ahk_group L2Group" 
; -------------------------------------

const_GuiTitle      := "L2Remote"

; ==============================================================================
; 1. СИСТЕМНЫЙ СТАРТ
; ==============================================================================
if !A_IsAdmin {
    try Run "*RunAs " . A_ScriptFullPath
    ExitApp
}
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")

; ==============================================================================
; 2. ДРАЙВЕР
; ==============================================================================
try {
    IbSendInit(const_InitDrive, 1) 
} catch as e {
    MsgBox("Ошибка инициализации драйвера [" . const_InitDrive . "]: " . e.Message)
    ExitApp
}

; ==============================================================================
; 3. ИНТЕРФЕЙС
; ==============================================================================
isRMBDown := false 
isLMBDown := false 
isMiniMode := false 

myGui := Gui("+AlwaysOnTop +ToolWindow -Caption", const_GuiTitle)
myGui.SetFont("s9", "Segoe UI") 
myGui.BackColor := "Black"

; Убрал упоминание Esc из текста
txtStatus := myGui.Add("Text", "cWhite Center w300", "F1:HoldL F2:HoldR F3:Farm F4:Paste F5:Type F6:Enter")

txtStatus.OnEvent("Click", (*) => PostMessage(0xA1, 2, 0, , "ahk_id " . myGui.Hwnd))
txtStatus.OnEvent("ContextMenu", ToggleMiniMode)

myGui.Show("NoActivate x0 y0")
SetTimer(SafetyCheck, 200)

; ==============================================================================
; 4. ГОРЯЧИЕ КЛАВИШИ
; ==============================================================================
HotIf (*) => WinActive(const_TargetExe)
    Hotkey("*" . const_KeyLClick, StartLeftHold)
    Hotkey("*" . const_KeyLClick . " Up", StopLeftHold)
    Hotkey("*" . const_KeyRHold, StartRightHold)
    Hotkey("*" . const_KeyRHold . " Up", StopRightHold)
    Hotkey("*" . const_KeyFarm, DoToggleFarm)
    Hotkey(const_KeyPaste, DoPasteInput)
    Hotkey(const_KeyType, DoTypeClipboard)
    Hotkey(const_KeyEnter, DoSendEnter)
HotIf 

; Логика Exit (Esc) полностью удалена.
; Закрывать скрипт через Tray Icon (ПКМ по значку H возле часов -> Exit).

; ==============================================================================
; ЛОГИКА МЫШИ
; ==============================================================================
StartLeftHold(*) {
    global isLMBDown
    if isLMBDown 
        return
    if WinActive(const_TargetExe) {
        isLMBDown := true
        IbClick("Left Down")
        UpdateStatus("L-HOLD", "c00FFFF")
    }
}

StopLeftHold(*) {
    global isLMBDown
    if isLMBDown {
        IbClick("Left Up")
        isLMBDown := false
        ResetStatus()
    }
}

StartRightHold(*) {
    global isRMBDown
    if isRMBDown 
        return
    if WinActive(const_TargetExe) {
        isRMBDown := true
        IbClick("Right Down")
        UpdateStatus("R-HOLD", "cRed")
    }
}

StopRightHold(*) {
    global isRMBDown
    if isRMBDown {
        IbClick("Right Up")
        isRMBDown := false
        ResetStatus()
    }
}

ReleaseAllMouse() {
    global isRMBDown, isLMBDown
    if isRMBDown {
        IbClick("Right Up")
        isRMBDown := false
    }
    if isLMBDown {
        IbClick("Left Up")
        isLMBDown := false
    }
    ResetStatus()
}

; ==============================================================================
; ЛОГИКА КЛАВИАТУРЫ
; ==============================================================================
DoToggleFarm(*) {
    if !WinActive(const_TargetExe)
        return
    UpdateStatus("FARM [ Z ]", "cLime")
    IbSend("{z down}")
    Sleep(50) 
    IbSend("{z up}")
    SetTimer(ResetStatus, -300)
}

DoPasteInput(*) {
    if (isRMBDown || isLMBDown)
        ReleaseAllMouse()
    if (A_Clipboard == "") {
        UpdateStatus("Clip Empty!", "cRed")
        SetTimer(ResetStatus, -1000)
        return
    }
    UpdateStatus("Pasting...", "cYellow")
    IbSend("^v")
    SetTimer(ResetStatus, -500)
}

DoTypeClipboard(*) {
    if (isRMBDown || isLMBDown)
        ReleaseAllMouse()
    if (A_Clipboard == "") {
        UpdateStatus("Clip Empty!", "cRed")
        SetTimer(ResetStatus, -1000)
        return
    }
    UpdateStatus("Typing...", "cFuchsia")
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
    UpdateStatus("ENTER", "cLime")
    IbSend("{Enter}")
    SetTimer(ResetStatus, -300)
}

; ==============================================================================
; GUI И СТАТУС
; ==============================================================================
ToggleMiniMode(*) {
    global isMiniMode
    isMiniMode := !isMiniMode
    if (isMiniMode) {
        txtStatus.Move(,, 30)
        myGui.Show("AutoSize NoActivate")
        txtStatus.Text := "+"
    } else {
        txtStatus.Move(,, 420) 
        myGui.Show("AutoSize NoActivate")
        ResetStatus()
    }
}

UpdateStatus(text, colorOpt) {
    txtStatus.Opt(colorOpt)
    if (!isMiniMode)
        txtStatus.Text := text
}

ResetStatus() {
    global isRMBDown, isLMBDown, isMiniMode
    if (isRMBDown) {
        txtStatus.Opt("cRed")
        if (!isMiniMode) txtStatus.Text := "[ RMB HOLD ]"
        return
    }
    if (isLMBDown) {
        txtStatus.Opt("c00FFFF")
        if (!isMiniMode) txtStatus.Text := "[ LMB HOLD ]"
        return
    }
    txtStatus.Opt("cWhite")
    if (isMiniMode)
        txtStatus.Text := "+"
    else
        txtStatus.Text := "F1:HoldL F2:HoldR F3:Farm F4:Paste F5:Type F6:Enter"
}

SafetyCheck() {
    global isRMBDown, isLMBDown
    if !WinActive(const_TargetExe) {
        if (isRMBDown || isLMBDown) {
            ReleaseAllMouse()
            UpdateStatus("Safety Rel", "cFuchsia")
            SetTimer(ResetStatus, -1000)
        }
    }
}