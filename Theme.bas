B4A=true
Group=UI
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'Theme - colours of the app, light and dark. The palette is the one of LoteDoc.
'Call Load before building the interface. Until then the values are the dark ones,
'so the Marquee screen (which runs alone on the TV) can use them directly.

Sub Process_Globals
	'Set by Apply; different in the light and dark themes
	Public Dark As Boolean = True
	Public BACKGROUND As Int = 0xFF16191D
	Public SURFACE As Int = 0xFF282D33
	Public SURFACE_DARK As Int = 0xFF1D2125 'side bar, centre of the D-pad, inner cards
	Public SURFACE_SOFT As Int = 0xFF333940 'track of the choices in Settings
	Public BORDER As Int = 0xFF3B4249
	Public PRESSED As Int = 0xFF3E454D
	Public TEXT As Int = 0xFFF5F6F7
	Public MUTED As Int = 0xFFB1B8C0
	Public ACCENT As Int = 0xFFFF7A45 'text and icons
	Public ACCENT_SOFT As Int = 0xFF42322C 'background of the selected item
	Public RED As Int = 0xFFFF6B5E
	Public GREEN As Int = 0xFF5FD08B
	Public YELLOW As Int = 0xFFFFC163
	Public RIPPLE As Int = 0x44FFFFFF
	Public OVERLAY As Int = 0xF516191D

	'Brand colours for the app shortcuts
	Public YOUTUBE As Int = 0xFFFF5A50
	Public NETFLIX As Int = 0xFFFF4D57
	Public PRIME_VIDEO As Int = 0xFF3DBDEB

	'The same in both themes: background of the main buttons, with white text
	Public Const PRIMARY As Int = 0xFFDE3A1F
	Public Const PRIMARY_PRESSED As Int = 0xFFC73119

	Private Const SETTING_KEY As String = "theme"
End Sub

'Applies the theme chosen by the user.
Public Sub Load
	Dim choice As String = Preference
	If choice = "auto" Then
		Apply(DeviceIsDark)
	Else
		Apply(choice = "dark")
	End If
End Sub

'Choices of the user. The computer has no "auto".
Public Sub Choices As List
	#If B4A
	Return Array("auto", "light", "dark")
	#Else
	Return Array("dark", "light")
	#End If
End Sub

Public Sub Preference As String
	Dim codes As List = Choices
	Dim saved As String = TvStore.GetSetting(SETTING_KEY, codes.Get(0))
	If codes.IndexOf(saved) < 0 Then Return codes.Get(0)
	Return saved
End Sub

'Saves the choice of the user. The interface must be rebuilt afterwards.
Public Sub SetPreference (Code As String)
	TvStore.SaveSetting(SETTING_KEY, Code)
	Load
End Sub

Private Sub DeviceIsDark As Boolean
	#If B4A
	Try
		Dim jo As JavaObject
		jo.InitializeStatic("android.content.res.Resources")
		Dim config As JavaObject = jo.RunMethodJO("getSystem", Null).RunMethodJO("getConfiguration", Null)
		Dim mode As Int = config.GetField("uiMode")
		Return Bit.And(mode, 0x30) = 0x20
	Catch
		Log(LastException)
	End Try
	#End If
	Return True
End Sub

Public Sub Apply (UseDark As Boolean)
	Dark = UseDark
	If Dark Then
		BACKGROUND = 0xFF16191D
		SURFACE = 0xFF282D33
		SURFACE_DARK = 0xFF1D2125
		SURFACE_SOFT = 0xFF333940
		BORDER = 0xFF3B4249
		PRESSED = 0xFF3E454D
		TEXT = 0xFFF5F6F7
		MUTED = 0xFFB1B8C0
		ACCENT = 0xFFFF7A45
		ACCENT_SOFT = 0xFF42322C
		RED = 0xFFFF6B5E
		GREEN = 0xFF5FD08B
		YELLOW = 0xFFFFC163
		RIPPLE = 0x44FFFFFF
		OVERLAY = 0xF516191D
		YOUTUBE = 0xFFFF5A50
		NETFLIX = 0xFFFF4D57
		PRIME_VIDEO = 0xFF3DBDEB
	Else
		BACKGROUND = 0xFFF5F5FA
		SURFACE = 0xFFFFFFFF
		SURFACE_DARK = 0xFFF3F3F6
		SURFACE_SOFT = 0xFFF3F3F6
		BORDER = 0xFFE3E3EC
		PRESSED = 0xFFE9E9F1
		TEXT = 0xFF26262B
		MUTED = 0xFF5F5F6B
		ACCENT = 0xFFCF3318
		ACCENT_SOFT = 0xFFFFE9E4
		RED = 0xFFC62828
		GREEN = 0xFF13793B
		YELLOW = 0xFF945200
		RIPPLE = 0x22000000
		OVERLAY = 0xF5F5F5FA
		YOUTUBE = 0xFFD3190F
		NETFLIX = 0xFFC4070F
		PRIME_VIDEO = 0xFF00719C
	End If
End Sub
