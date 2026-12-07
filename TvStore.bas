B4A=true
Group=Utils
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'TvStore - persistent data: the last connected TV (for auto reconnect) and app settings.

Sub Process_Globals
	'Services: "name:port" list found by TvDiscovery, e.g. "adb:5555,atv:6466".
	Type TvDevice (Ip As String, Name As String, Port As Int, Services As String)
	Private xui As XUI
	Private Const LAST_TV_FILE As String = "last_tv.txt"
	Private Const SETTINGS_FILE As String = "settings.map"
	Private settings As Map
End Sub

Public Sub CreateDevice (Ip As String, Name As String) As TvDevice
	Dim d As TvDevice
	d.Initialize
	d.Ip = Ip
	d.Name = Name
	d.Port = 5555
	d.Services = ""
	Return d
End Sub

Public Sub SaveLast (Device As TvDevice)
	File.WriteString(xui.DefaultFolder, LAST_TV_FILE, Device.Ip & "|" & Device.Name & "|" & Device.Port)
End Sub

'Returns the last TV or an empty device (Ip = "") if none was saved.
Public Sub LoadLast As TvDevice
	If File.Exists(xui.DefaultFolder, LAST_TV_FILE) Then
		Dim parts() As String = Regex.Split("\|", File.ReadString(xui.DefaultFolder, LAST_TV_FILE))
		Dim d As TvDevice = CreateDevice(parts(0), "")
		If parts.Length >= 2 Then d.Name = parts(1)
		If parts.Length >= 3 And IsNumber(parts(2)) Then d.Port = parts(2)
		Return d
	End If
	Return CreateDevice("", "")
End Sub

'---------- settings (key / value strings) ----------

Public Sub GetSetting (Key As String, DefaultValue As String) As String
	LoadSettings
	Return settings.GetDefault(Key, DefaultValue)
End Sub

Public Sub SaveSetting (Key As String, Value As String)
	LoadSettings
	settings.Put(Key, Value)
	File.WriteMap(xui.DefaultFolder, SETTINGS_FILE, settings)
End Sub

Private Sub LoadSettings
	If settings.IsInitialized Then Return
	If File.Exists(xui.DefaultFolder, SETTINGS_FILE) Then
		settings = File.ReadMap(xui.DefaultFolder, SETTINGS_FILE)
	Else
		settings.Initialize
	End If
End Sub
