B4A=true
Group=Utils
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'TvStore - remembers the last connected TV so the app can reconnect automatically.

Sub Process_Globals
	Type TvDevice (Ip As String, Name As String)
	Private xui As XUI
	Private Const FILE_NAME As String = "last_tv.txt"
End Sub

Public Sub CreateDevice (Ip As String, Name As String) As TvDevice
	Dim d As TvDevice
	d.Initialize
	d.Ip = Ip
	d.Name = Name
	Return d
End Sub

Public Sub SaveLast (Device As TvDevice)
	File.WriteString(xui.DefaultFolder, FILE_NAME, Device.Ip & "|" & Device.Name)
End Sub

'Returns the last TV or an empty device (Ip = "") if none was saved.
Public Sub LoadLast As TvDevice
	If File.Exists(xui.DefaultFolder, FILE_NAME) Then
		Dim parts() As String = Regex.Split("\|", File.ReadString(xui.DefaultFolder, FILE_NAME))
		If parts.Length >= 2 Then Return CreateDevice(parts(0), parts(1))
		If parts.Length = 1 Then Return CreateDevice(parts(0), "")
	End If
	Return CreateDevice("", "")
End Sub
