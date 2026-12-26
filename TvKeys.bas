B4A=true
Group=Network
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'TvKeys - Android KeyEvent codes sent with "input keyevent <code>".
'Reference: https://developer.android.com/reference/android/view/KeyEvent
'(Not named KeyCodes because B4A already has a built-in KeyCodes object.)

Sub Process_Globals
	Public Const HOME As Int = 3
	Public Const BACK As Int = 4
	Public Const NUM_0 As Int = 7
	Public Const DPAD_UP As Int = 19
	Public Const DPAD_DOWN As Int = 20
	Public Const DPAD_LEFT As Int = 21
	Public Const DPAD_RIGHT As Int = 22
	Public Const DPAD_CENTER As Int = 23
	Public Const VOLUME_UP As Int = 24
	Public Const VOLUME_DOWN As Int = 25
	Public Const POWER_BUTTON As Int = 26
	Public Const SPACE As Int = 62
	Public Const ENTER As Int = 66
	Public Const DEL As Int = 67
	Public Const MENU As Int = 82
	Public Const MEDIA_PLAY_PAUSE As Int = 85
	Public Const MEDIA_REWIND As Int = 89
	Public Const MEDIA_FAST_FORWARD As Int = 90
	Public Const ESCAPE As Int = 111
	Public Const VOLUME_MUTE As Int = 164
	Public Const CHANNEL_UP As Int = 166
	Public Const CHANNEL_DOWN As Int = 167
	Public Const GUIDE As Int = 172
	Public Const SETTINGS As Int = 176
	Public Const TV_INPUT As Int = 178
End Sub

'Returns the key code of a digit (0-9).
Public Sub Digit (Number As Int) As Int
	Return NUM_0 + Number
End Sub
