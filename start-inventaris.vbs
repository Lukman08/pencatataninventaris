Option Explicit

Dim shell, fso, folder, serverPath, tempFolder, errorLogPath, activeFilePath
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")

folder = fso.GetParentFolderName(WScript.ScriptFullName)
serverPath = fso.BuildPath(folder, "server.ps1")
tempFolder = shell.ExpandEnvironmentStrings("%TEMP%")
errorLogPath = fso.BuildPath(tempFolder, "inventaris-server-error.log")
activeFilePath = fso.BuildPath(tempFolder, "inventaris-server-active.txt")

Function HttpGetText(url, timeoutMs)
    On Error Resume Next
    Dim req
    Set req = CreateObject("WinHttp.WinHttpRequest.5.1")
    If Err.Number <> 0 Then
        Err.Clear
        Set req = CreateObject("MSXML2.ServerXMLHTTP.6.0")
    End If
    If Err.Number <> 0 Then
        HttpGetText = ""
        Exit Function
    End If
    req.SetTimeouts timeoutMs, timeoutMs, timeoutMs, timeoutMs
    Err.Clear
    req.Open "GET", url, False
    req.Send
    If Err.Number = 0 Then
        If req.Status = 200 Then
            HttpGetText = req.ResponseText
            Exit Function
        End If
    End If
    Err.Clear
    HttpGetText = ""
End Function

Function ExtractJsonStringField(jsonText, fieldName)
    Dim token, startPos, endPos
    token = """" & fieldName & """:"""
    startPos = InStr(1, jsonText, token, vbTextCompare)
    If startPos = 0 Then
        ExtractJsonStringField = ""
        Exit Function
    End If
    startPos = startPos + Len(token)
    endPos = InStr(startPos, jsonText, """", vbBinaryCompare)
    If endPos <= startPos Then
        ExtractJsonStringField = ""
        Exit Function
    End If
    ExtractJsonStringField = Mid(jsonText, startPos, endPos - startPos)
End Function

Function IsInventoryServerResponse(text)
    If Len(text) = 0 Then
        IsInventoryServerResponse = False
    ElseIf InStr(1, text, """app"":""inventaris""", vbTextCompare) > 0 Then
        IsInventoryServerResponse = True
    Else
        IsInventoryServerResponse = False
    End If
End Function

Function ReadSmallTextFile(path)
    On Error Resume Next
    Dim stream, txt
    If Not fso.FileExists(path) Then
        ReadSmallTextFile = ""
        Exit Function
    End If
    Set stream = fso.OpenTextFile(path, 1, False)
    If Err.Number <> 0 Then
        Err.Clear
        ReadSmallTextFile = ""
        Exit Function
    End If
    txt = ""
    If Not stream.AtEndOfStream Then txt = stream.ReadAll()
    stream.Close
    ReadSmallTextFile = Trim(txt)
End Function

Function ProbeActiveInventoryServer(timeoutMs)
    Dim recordedPort, infoText
    recordedPort = ReadSmallTextFile(activeFilePath)
    If IsNumeric(recordedPort) Then
        infoText = HttpGetText("http://127.0.0.1:" & recordedPort & "/api/server-info", timeoutMs)
        If IsInventoryServerResponse(infoText) Then
            ProbeActiveInventoryServer = infoText
            Exit Function
        End If
    End If
    infoText = HttpGetText("http://127.0.0.1:8765/api/server-info", timeoutMs)
    If IsInventoryServerResponse(infoText) Then
        ProbeActiveInventoryServer = infoText
        Exit Function
    End If
    ProbeActiveInventoryServer = ""
End Function

Function ResolveBrowserTarget(infoJson)
    Dim lanUrl, localUrl, healthCheck
    lanUrl = ExtractJsonStringField(infoJson, "lanUrl")
    localUrl = ExtractJsonStringField(infoJson, "localUrl")
    If Len(localUrl) = 0 Then localUrl = "http://localhost:8765"
    If Len(lanUrl) > 0 And InStr(1, lanUrl, "127.0.0.1", vbBinaryCompare) = 0 Then
        healthCheck = HttpGetText(lanUrl & "/api/health", 350)
        If IsInventoryServerResponse(healthCheck) Then
            ResolveBrowserTarget = lanUrl & "/"
            Exit Function
        End If
    End If
    ResolveBrowserTarget = localUrl & "/"
End Function

Sub OpenUrl(targetUrl)
    shell.Run """" & targetUrl & """", 1, False
End Sub

Dim existingInfo
existingInfo = ProbeActiveInventoryServer(350)
If IsInventoryServerResponse(existingInfo) Then
    OpenUrl ResolveBrowserTarget(existingInfo)
    WScript.Quit 0
End If

If Not fso.FileExists(serverPath) Then
    MsgBox "Yah, file server.ps1 nggak ketemu di folder ini:" & vbCrLf & folder, vbCritical, "Aplikasi Inventaris"
    WScript.Quit 1
End If

On Error Resume Next
If fso.FileExists(errorLogPath) Then fso.DeleteFile errorLogPath, True
If fso.FileExists(activeFilePath) Then fso.DeleteFile activeFilePath, True
Err.Clear
On Error GoTo 0

Dim winDir, psExe, launchCmd
winDir = shell.ExpandEnvironmentStrings("%SystemRoot%")
psExe = fso.BuildPath(winDir, "System32\WindowsPowerShell\v1.0\powershell.exe")
If Not fso.FileExists(psExe) Then psExe = "powershell.exe"

launchCmd = """" & psExe & """ -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & serverPath & """ -NoBrowser"
shell.Run launchCmd, 0, False

Dim attempt, infoResp, errText
For attempt = 1 To 40
    WScript.Sleep 200
    errText = ReadSmallTextFile(errorLogPath)
    If Len(errText) > 0 Then
        MsgBox "Waduh, server inventaris gagal nyala nih:" & vbCrLf & vbCrLf & errText, vbCritical, "Aplikasi Inventaris"
        WScript.Quit 1
    End If
    infoResp = ProbeActiveInventoryServer(350)
    If IsInventoryServerResponse(infoResp) Then
        OpenUrl ResolveBrowserTarget(infoResp)
        WScript.Quit 0
    End If
Next

errText = ReadSmallTextFile(errorLogPath)
If Len(errText) > 0 Then
    MsgBox "Waduh, server inventaris gagal nyala nih:" & vbCrLf & vbCrLf & errText, vbCritical, "Aplikasi Inventaris"
Else
    MsgBox "Hmm, server inventaris belum nyaut nih." & vbCrLf & _
           "Coba cek PowerShell-nya boleh jalan nggak, atau buka server.ps1 langsung buat lihat detailnya ya.", vbExclamation, "Aplikasi Inventaris"
End If
WScript.Quit 1
