B4A=true
Group=Network
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'TvStateParser - reads the real TV state (mute, playback, volume, screen on/off)
'from the output of QUERY_COMMAND (dumpsys audio / media_session / power).
'Values are 1 = yes, 0 = no, -1 = unknown.

Sub Process_Globals
	Type TvState (Muted As Int, Playing As Int, Awake As Int, Volume As Int)

	'One shell command for everything, split by markers.
	Public Const QUERY_COMMAND As String = "dumpsys audio | grep -A 6 STREAM_MUSIC; echo '#MEDIA'; dumpsys media_session | grep 'state=PlaybackState'; echo '#POWER'; dumpsys power | grep -m 1 mWakefulness="
End Sub

Public Sub NewState As TvState
	Dim st As TvState
	st.Initialize
	st.Muted = -1
	st.Playing = -1
	st.Awake = -1
	st.Volume = -1
	Return st
End Sub

'Updates State with the values found in Text. Values not found are kept.
Public Sub Parse (Text As String, State As TvState)
	Dim audio As String = Text
	Dim media As String = ""
	Dim powerInfo As String = ""
	Dim iMedia As Int = Text.IndexOf("#MEDIA")
	Dim iPower As Int = Text.IndexOf("#POWER")
	If iMedia >= 0 And iPower > iMedia Then
		audio = Text.SubString2(0, iMedia)
		media = Text.SubString2(iMedia, iPower)
		powerInfo = Text.SubString(iPower)
	End If

	'Mute: first "Muted: true/false" line of the STREAM_MUSIC block
	Dim m As Matcher = Regex.Matcher2("muted:\s*(true|false)", Regex.CASE_INSENSITIVE, audio)
	If m.Find Then
		If m.Group(1).ToLowerCase = "true" Then State.Muted = 1 Else State.Muted = 0
	End If

	'Volume: "Current: 2 (speaker): 8, ..." -> first value after "):"
	Dim mv As Matcher = Regex.Matcher("Current:[^\n]*?\):\s*(\d+)", audio)
	If mv.Find Then State.Volume = mv.Group(1)

	'Playback: PlaybackState state=3 means "playing"
	Dim mp As Matcher = Regex.Matcher("state=PlaybackState \{state=(\d+)", media)
	Dim anySession As Boolean = False
	Dim anyPlaying As Boolean = False
	Do While mp.Find
		anySession = True
		If mp.Group(1) = "3" Then anyPlaying = True
	Loop
	If anyPlaying Then
		State.Playing = 1
	Else If anySession Then
		State.Playing = 0
	End If

	'Screen: Awake = on; Asleep / Dozing = standby
	If powerInfo.Contains("Awake") Then
		State.Awake = 1
	Else If powerInfo.Contains("Asleep") Or powerInfo.Contains("Dozing") Then
		State.Awake = 0
	End If
End Sub
