Option Explicit
Dim fs, sh, q, ps, script, cmd
Set fs = CreateObject("Scripting.FileSystemObject")
Set sh = CreateObject("WScript.Shell")
q = Chr(34)
ps = sh.ExpandEnvironmentStrings("%SystemRoot%") & "\System32\WindowsPowerShell\v1.0\powershell.exe"
script = fs.BuildPath(fs.GetParentFolderName(WScript.ScriptFullName), "Baobao.ps1")
If Not fs.FileExists(script) Then
  MsgBox "Keep Start-Baobao-Silent.vbs next to Baobao.ps1.", 48, "Baobao"
  WScript.Quit 1
End If
cmd = q & ps & q & " -NoLogo -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File " & q & script & q
sh.Run cmd, 0, False
