B4A=true
Group=Utils
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'Lang - user interface texts in English and Portuguese (pt-PT).
'The language follows the device language. To add a language, create a LoadXxx sub
'with the same keys and call it in Load.

Sub Process_Globals
	Private texts As Map
End Sub

'Loads the texts for the device language. Called automatically on first use.
Public Sub Load
	texts.Initialize
	LoadEnglish
	If DeviceLanguage = "pt" Then LoadPortuguese 'overrides the English texts
End Sub

'Returns the text for Key (or the key itself if it does not exist).
Public Sub Get (Key As String) As String
	If texts.IsInitialized = False Then Load
	Return texts.GetDefault(Key, Key)
End Sub

'Returns the text for Key replacing {0}, {1}... with Values.
Public Sub Format (Key As String, Values() As String) As String
	Dim s As String = Get(Key)
	For i = 0 To Values.Length - 1
		s = s.Replace("{" & i & "}", Values(i))
	Next
	Return s
End Sub

'Two letter code of the device language, e.g. "en" or "pt".
Public Sub DeviceLanguage As String
	Try
		Dim locale As JavaObject
		locale.InitializeStatic("java.util.Locale")
		Dim current As JavaObject = locale.RunMethod("getDefault", Null)
		Return current.RunMethod("getLanguage", Null)
	Catch
		Return "en"
	End Try
End Sub

Private Sub LoadEnglish
	texts.Put("app_title", "Smart TV Remote")
	texts.Put("tab_home", "Home")
	texts.Put("tab_mouse", "Mouse")
	texts.Put("tab_keyboard", "Keyboard")
	texts.Put("tab_mirror", "Mirror")
	texts.Put("choose_tv", "Choose TV")
	texts.Put("connecting", "Connecting...")
	texts.Put("picker_title", "Connect to TV")
	texts.Put("scanning", "Searching for TVs on your Wi-Fi...")
	texts.Put("no_tv_found", "No TV found. Check the Wi-Fi and that ADB debugging is enabled on the TV.")
	texts.Put("one_tv_found", "1 TV found. Tap to connect.")
	texts.Put("many_tvs_found", "{0} TVs found. Tap to connect.")
	texts.Put("scan_again", "Search again")
	texts.Put("manual_ip_hint", "Manual IP (e.g. 192.168.1.132)")
	texts.Put("connect", "Connect")
	texts.Put("close", "Close")
	texts.Put("enter_ip", "Type the TV IP address")
	texts.Put("connecting_to", "Connecting to {0} ({1})...")
	texts.Put("connected_to", "Connected to {0}")
	texts.Put("auth_prompt", "On the TV, accept the debugging request (Always allow)")
	texts.Put("auth_refused", "The TV refused the authorization")
	texts.Put("connection_lost", "Connection lost (the TV may be off)")
	texts.Put("cannot_connect", "Could not connect to {0}")
	texts.Put("not_connected", "Not connected to the TV")
	texts.Put("default_tv_name", "Android TV")
	texts.Put("tv_with_ip", "TV {0}")
	texts.Put("touchpad_title", "Touchpad")
	texts.Put("touchpad_hint", "Swipe to move" & CRLF & "Tap = OK · Long press = Back")
	texts.Put("keyboard_title", "Keyboard")
	texts.Put("keyboard_placeholder", "Type here...")
	texts.Put("keyboard_hint", "Use your phone keyboard: the text appears on the TV as you type.")
	texts.Put("open_keyboard", "Open keyboard")
	texts.Put("space", "Space")
	texts.Put("mirror_title", "Mirror screen")
	texts.Put("mirror_loading", "Getting the TV image...")
	texts.Put("mirror_hint", "Tap or swipe on the image to control the TV.")
	texts.Put("mirror_connect_first", "Connect to the TV first.")
	texts.Put("mirror_error", "Could not read the TV screen.")
	texts.Put("vol", "VOL")
	texts.Put("ch", "CH")
End Sub

Private Sub LoadPortuguese
	texts.Put("app_title", "Comando Smart TV")
	texts.Put("tab_home", "Home")
	texts.Put("tab_mouse", "Rato")
	texts.Put("tab_keyboard", "Teclado")
	texts.Put("tab_mirror", "Espelhar")
	texts.Put("choose_tv", "Escolher TV")
	texts.Put("connecting", "A ligar...")
	texts.Put("picker_title", "Ligar à TV")
	texts.Put("scanning", "A procurar TVs na rede Wi-Fi...")
	texts.Put("no_tv_found", "Nenhuma TV encontrada. Confirme o Wi-Fi e a depuração ADB na TV.")
	texts.Put("one_tv_found", "1 TV encontrada. Toque para ligar.")
	texts.Put("many_tvs_found", "{0} TVs encontradas. Toque para ligar.")
	texts.Put("scan_again", "Procurar novamente")
	texts.Put("manual_ip_hint", "IP manual (ex: 192.168.1.132)")
	texts.Put("connect", "Ligar")
	texts.Put("close", "Fechar")
	texts.Put("enter_ip", "Escreva o IP da TV")
	texts.Put("connecting_to", "A ligar a {0} ({1})...")
	texts.Put("connected_to", "Ligado a {0}")
	texts.Put("auth_prompt", "Na TV, aceite o pedido de depuração (Permitir sempre)")
	texts.Put("auth_refused", "A TV recusou a autorização")
	texts.Put("connection_lost", "Ligação perdida (a TV pode ter sido desligada)")
	texts.Put("cannot_connect", "Não foi possível ligar a {0}")
	texts.Put("not_connected", "Sem ligação à TV")
	texts.Put("default_tv_name", "TV Android")
	texts.Put("tv_with_ip", "TV {0}")
	texts.Put("touchpad_title", "Touchpad")
	texts.Put("touchpad_hint", "Deslize para mover" & CRLF & "Toque = OK · Toque longo = Voltar")
	texts.Put("keyboard_title", "Teclado")
	texts.Put("keyboard_placeholder", "Escreva aqui...")
	texts.Put("keyboard_hint", "Use o teclado do telemóvel: o texto aparece na TV enquanto escreve.")
	texts.Put("open_keyboard", "Abrir teclado")
	texts.Put("space", "Espaço")
	texts.Put("mirror_title", "Espelhar ecrã")
	texts.Put("mirror_loading", "A obter imagem da TV...")
	texts.Put("mirror_hint", "Toque ou deslize na imagem para controlar a TV.")
	texts.Put("mirror_connect_first", "Ligue-se primeiro à TV.")
	texts.Put("mirror_error", "Não foi possível ler o ecrã da TV.")
	texts.Put("vol", "VOL")
	texts.Put("ch", "CH")
End Sub
