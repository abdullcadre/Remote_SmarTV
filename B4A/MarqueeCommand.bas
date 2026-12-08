B4A=true
Group=Network
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'MarqueeCommand - builds the commands that control the Marquee screen on the TV.
'The Marquee is an Activity of this same Android app (Marquee.bas). The phone installs its
'own APK on the TV; the desktop installs the APK built by the B4A project. The controller
'starts it with "am start" and extras:
'  cmd     play | update | pause | stop | close
'  text    the text (one line)
'  speed   1..10
'  size    text height in % of the screen height (10..60)
'  fg, bg  colours "#RRGGBB"
'  dir     rtl (to the left) | ltr (to the right)
'  repeat  1 | 0
'  font    0 = system bold, 1..4 = Dotline Light / Regular / Bold / Heavy
'  seq     unique id, so a command is applied only once

Sub Process_Globals
	Type MarqueeSettings (Text As String, Speed As Int, SizePercent As Int, TextColor As Int, BackColor As Int, RightToLeft As Boolean, Repeat As Boolean, FontIndex As Int)

	Public Const PACKAGE_NAME As String = "com.abdullcadre.smarttvremote"
	Public Const ACTIVITY_NAME As String = ".marquee"
	'QueryResult tag of the commands (the output says whether the app is missing on the TV)
	Public Const COMMAND_TAG As String = "marquee_cmd"
	'TransferCompleted tag of the installation
	Public Const INSTALL_TAG As String = "marquee:install"
	Public Const MIN_SPEED As Int = 1
	Public Const MAX_SPEED As Int = 10
	Public Const MIN_SIZE As Int = 10
	Public Const MAX_SIZE As Int = 60
	'Dotline Bold. The font files are in B4A/Files and B4J/Files (see README: Fonts).
	Public Const DEFAULT_FONT As Int = 3
	Private seqCounter As Long
	Private xui As XUI
End Sub

'Font files of the Marquee; index 0 = the system bold font.
Public Sub FontFiles As String()
	Return Array As String("", "dotline_light.ttf", "dotline_regular.ttf", "dotline_bold.ttf", "dotline_heavy.ttf")
End Sub

'Valid font index (unknown values give the default).
Public Sub CheckFont (Index As Int) As Int
	Dim files() As String = FontFiles
	If Index < 0 Or Index >= files.Length Then Return DEFAULT_FONT
	Return Index
End Sub

'Font of the Marquee. If the font file is missing, the system bold font is used.
Public Sub LoadFont (Index As Int, Size As Float) As B4XFont
	Dim files() As String = FontFiles
	Dim fileName As String = files(CheckFont(Index))
	If fileName = "" Then Return xui.CreateDefaultBoldFont(Size)
	Try
		If File.Exists(File.DirAssets, fileName) = False Then Return xui.CreateDefaultBoldFont(Size)
		#If B4A
		Return xui.CreateFont(Typeface.LoadFromAssets(fileName), Size)
		#Else If B4J
		Dim fx As JFX
		Return xui.CreateFont(fx.LoadFont(File.DirAssets, fileName, Size), Size)
		#End If
	Catch
		Log("[Marquee] font " & fileName & ": " & LastException.Message)
	End Try
	Return xui.CreateDefaultBoldFont(Size)
End Sub

Public Sub TextColors As Int()
	Return Array As Int(0xFFFFFFFF, 0xFFFFD60A, 0xFFFF453A, 0xFF30D158, 0xFF64D2FF)
End Sub

Public Sub BackColors As Int()
	Return Array As Int(0xFF000000, 0xFF0A3D91, 0xFF7A0000, 0xFF0B4F2A, 0xFFFFFFFF)
End Sub

'Shell command for the TV.
Public Sub Build (Command As String, Settings As MarqueeSettings) As String
	seqCounter = seqCounter + 1
	Dim sb As StringBuilder
	sb.Initialize
	sb.Append("am start -n ").Append(PACKAGE_NAME).Append("/").Append(ACTIVITY_NAME)
	sb.Append(" --es cmd ").Append(Command)
	sb.Append(" --es seq ").Append(DateTime.Now).Append("_").Append(seqCounter)
	Dim textArg As String = ShellArg(Settings.Text.Replace(CRLF, "   "))
	Dim fgArg As String = ShellArg(ColorHex(Settings.TextColor))
	Dim bgArg As String = ShellArg(ColorHex(Settings.BackColor))
	sb.Append(" --es text ").Append(textArg)
	sb.Append(" --es speed ").Append(Settings.Speed)
	sb.Append(" --es size ").Append(Settings.SizePercent)
	sb.Append(" --es fg ").Append(fgArg)
	sb.Append(" --es bg ").Append(bgArg)
	sb.Append(" --es font ").Append(CheckFont(Settings.FontIndex))
	If Settings.RightToLeft Then sb.Append(" --es dir rtl") Else sb.Append(" --es dir ltr")
	If Settings.Repeat Then sb.Append(" --es repeat 1") Else sb.Append(" --es repeat 0")
	Return sb.ToString
End Sub

'True when the output of a command says that the Marquee is not installed on the TV
'(or the installed app is an old version without it).
Public Sub NeedsInstall (Output As String) As Boolean
	Dim o As String = Output.ToLowerCase
	Return o.Contains("does not exist") Or o.Contains("unable to resolve") Or o.Contains("error type")
End Sub

'"#RRGGBB"
Public Sub ColorHex (Value As Int) As String
	Dim hex As String = Bit.ToHexString(Bit.And(Value, 0xFFFFFF)).ToUpperCase
	Do While hex.Length < 6
		hex = "0" & hex
	Loop
	Return "#" & hex
End Sub

'"#RRGGBB" -> colour (opaque). Invalid text gives Default.
Public Sub ParseColor (Text As String, Fallback As Int) As Int
	Try
		Dim hex As String = Text.Trim.Replace("#", "")
		If hex.Length <> 6 Then Return Fallback
		Return Bit.Or(0xFF000000, Bit.ParseInt(hex, 16))
	Catch
		Return Fallback
	End Try
End Sub

'Wraps a value in single quotes for the TV shell (a ' inside becomes '\'').
Private Sub ShellArg (Value As String) As String
	Dim apostrophe As String = Chr(39)
	Return apostrophe & Value.Replace(apostrophe, apostrophe & "\" & apostrophe & apostrophe) & apostrophe
End Sub

'---------- settings (remembered between sessions) ----------

Public Sub LoadSettings As MarqueeSettings
	Dim s As MarqueeSettings
	s.Initialize
	s.Text = TvStore.GetSetting("marquee_text", "")
	s.Speed = Max(MIN_SPEED, Min(MAX_SPEED, TvStore.GetSetting("marquee_speed", "4")))
	s.SizePercent = Max(MIN_SIZE, Min(MAX_SIZE, TvStore.GetSetting("marquee_size", "30")))
	s.TextColor = ParseColor(TvStore.GetSetting("marquee_fg", "#FFFFFF"), 0xFFFFFFFF)
	s.BackColor = ParseColor(TvStore.GetSetting("marquee_bg", "#000000"), 0xFF000000)
	s.RightToLeft = TvStore.GetSetting("marquee_dir", "rtl") = "rtl"
	s.Repeat = TvStore.GetSetting("marquee_repeat", "1") = "1"
	s.FontIndex = CheckFont(TvStore.GetSetting("marquee_font", DEFAULT_FONT))
	Return s
End Sub

Public Sub SaveSettings (Settings As MarqueeSettings)
	TvStore.SaveSetting("marquee_text", Settings.Text)
	TvStore.SaveSetting("marquee_speed", Settings.Speed)
	TvStore.SaveSetting("marquee_size", Settings.SizePercent)
	TvStore.SaveSetting("marquee_fg", ColorHex(Settings.TextColor))
	TvStore.SaveSetting("marquee_bg", ColorHex(Settings.BackColor))
	If Settings.RightToLeft Then TvStore.SaveSetting("marquee_dir", "rtl") Else TvStore.SaveSetting("marquee_dir", "ltr")
	If Settings.Repeat Then TvStore.SaveSetting("marquee_repeat", "1") Else TvStore.SaveSetting("marquee_repeat", "0")
	TvStore.SaveSetting("marquee_font", Settings.FontIndex)
End Sub
