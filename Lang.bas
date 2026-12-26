B4A=true
Group=Utils
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'Lang - user interface texts (English and Portuguese pt-PT).
'By default the app follows the device language; the user can choose another one
'(saved with TvStore). To add a language: create a LoadXxx sub with the same keys,
'add its code to SupportedLanguages and call it in Load.

Sub Process_Globals
	Private texts As Map
	Public Const AUTO As String = "auto"
	Private Const SETTING_KEY As String = "language"
End Sub

'Language codes the user can choose ("auto" = device language).
Public Sub SupportedLanguages As List
	Return Array("auto", "en", "pt")
End Sub

'Loads the texts for the selected language. Called automatically on first use.
Public Sub Load
	texts.Initialize
	LoadEnglish
	If CurrentLanguage = "pt" Then LoadPortuguese 'overrides the English texts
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

'Language chosen by the user ("auto", "en", "pt").
Public Sub Preference As String
	Return TvStore.GetSetting(SETTING_KEY, AUTO)
End Sub

'Saves the user's choice and reloads the texts. The UI must be rebuilt afterwards.
Public Sub SetPreference (Code As String)
	TvStore.SaveSetting(SETTING_KEY, Code)
	Load
End Sub

'Next language in the list (used by "cycle" buttons).
Public Sub NextPreference As String
	Dim codes As List = SupportedLanguages
	Dim i As Int = codes.IndexOf(Preference)
	Return codes.Get((i + 1) Mod codes.Size)
End Sub

'Language actually used: the preference, or the device language when "auto".
Public Sub CurrentLanguage As String
	Dim pref As String = Preference
	If pref <> AUTO Then Return pref
	Dim device As String = DeviceLanguage
	If SupportedLanguages.IndexOf(device) > 0 Then Return device
	Return "en"
End Sub

'Display name of a language code.
Public Sub LanguageName (Code As String) As String
	Select Code
		Case "en"
			Return "English"
		Case "pt"
			Return "Português"
		Case Else
			Return Get("language_auto")
	End Select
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
	Dim m As Map = texts
	m.Put("app_title", "Smart TV Remote")
	m.Put("language", "Language")
	m.Put("language_auto", "Automatic (device)")
	'tabs
	m.Put("tab_home", "Remote")
	m.Put("tab_mouse", "Touchpad")
	m.Put("tool_keyboard", "Type on the TV")
	m.Put("tool_files", "Send and save files")
	m.Put("tool_mirror", "See and touch the TV")
	m.Put("tool_marquee", "Text scrolling on the TV")
	m.Put("tool_tv", "Search the network or type the IP")
	m.Put("tab_keyboard", "Keyboard")
	m.Put("tab_files", "Files")
	m.Put("tab_mirror", "Mirror")
	m.Put("tab_apps", "Apps")
	m.Put("tab_tools", "Tools")
	m.Put("tab_screen", "Screen")
	m.Put("tab_about", "About")
	m.Put("tab_marquee", "Marquee")
	m.Put("marquee_title", "Marquee on the TV")
	m.Put("marquee_placeholder", "Type the text to show on the TV...")
	m.Put("marquee_speed", "Speed: {0}")
	m.Put("marquee_size", "Text size: {0}% of the screen")
	m.Put("marquee_text_color", "Text colour")
	m.Put("marquee_back_color", "Background")
	m.Put("marquee_font", "Font")
	m.Put("marquee_left", "To the left")
	m.Put("marquee_right", "To the right")
	m.Put("marquee_repeat", "Repeat")
	m.Put("marquee_once", "Once")
	m.Put("marquee_close", "Close on TV")
	m.Put("marquee_preview", "PREVIEW")
	m.Put("marquee_hint", "The text scrolls full screen on the TV. The first time, the app is installed on the TV automatically.")
	m.Put("marquee_empty", "Type a text first")
	m.Put("marquee_sent", "Sent to the TV")
	m.Put("marquee_installing", "Installing the Marquee on the TV... {0}")
	m.Put("marquee_installed", "Marquee installed on the TV")
	m.Put("marquee_install_failed", "Could not install on the TV: {0}")
	m.Put("marquee_no_apk", "Build the Android project (B4A) first, or choose its APK.")
	m.Put("marquee_apk", "APK: {0}")
	m.Put("marquee_choose_apk", "Choose APK")
	m.Put("marquee_reinstall", "Install on the TV")
	m.Put("marquee_debug_apk", "Debug build: on the TV it needs the IDE and will not open. Compile in Release and install again.")
	m.Put("marquee_waiting", "Marquee - waiting for text from the remote")
	m.Put("about_version", "Version {0}")
	m.Put("about_portfolio", "Developer's portfolio")
	m.Put("about_privacy", "Privacy policy")
	m.Put("about_report", "Report a problem")
	m.Put("about_author", "Developed by {0}, {1}.")
	m.Put("about_local", "No account and no ads. The app talks only to your TV, on your Wi-Fi.")
	m.Put("tab_settings", "Settings")
	m.Put("theme", "Theme")
	m.Put("theme_auto", "Automatic")
	m.Put("theme_hint", "Colours of the app.")
	m.Put("language_hint", "Language of the app.")
	m.Put("about_icons", "Icons: Material Icons (Apache 2.0)")
	m.Put("theme_light", "Light")
	m.Put("theme_dark", "Dark")
	m.Put("screen_fps", "{0} fps")
	m.Put("screen_hint", "Click = tap · drag = swipe · right click = Back · wheel = scroll · type to write")
	m.Put("screen_smooth", "Smooth video (scrcpy)")
	'connection
	m.Put("choose_tv", "Choose TV")
	m.Put("connecting", "Connecting...")
	m.Put("picker_title", "Connect to TV")
	m.Put("devices_title", "TVs on the network")
	m.Put("scanning", "Searching for TVs on your Wi-Fi...")
	m.Put("no_tv_found", "No TV found. Check the Wi-Fi and that ADB debugging is enabled on the TV.")
	m.Put("one_tv_found", "1 TV found. Tap to connect.")
	m.Put("many_tvs_found", "{0} TVs found. Tap to connect.")
	m.Put("scan_again", "Search again")
	m.Put("manual_ip_hint", "Manual IP (e.g. 192.168.1.132)")
	m.Put("connect", "Connect")
	m.Put("disconnect", "Disconnect")
	m.Put("close", "Close")
	m.Put("enter_ip", "Type the TV IP address")
	m.Put("connecting_to", "Connecting to {0} ({1})...")
	m.Put("connected_to", "Connected to {0}")
	m.Put("auth_prompt", "On the TV, accept the debugging request (Always allow)")
	m.Put("auth_refused", "The TV refused the authorization")
	m.Put("connection_lost", "Connection lost (the TV may be off)")
	m.Put("cannot_connect", "Could not connect to {0}")
	m.Put("not_connected", "Not connected to the TV")
	m.Put("default_tv_name", "Android TV")
	m.Put("tv_with_ip", "TV {0}")
	m.Put("svc_adb", "ADB")
	m.Put("svc_adb_tls", "Wireless debugging")
	m.Put("svc_atv", "Android TV Remote")
	m.Put("needs_pairing", "This TV only offers {0}, which needs pairing. Pairing will come in the next version - for now enable ADB over network (port 5555) on the TV.")
	'touchpad / keyboard
	m.Put("touchpad_title", "Touchpad")
	m.Put("touchpad_hint", "Swipe to move" & CRLF & "Tap = OK · Long press = Back")
	m.Put("keyboard_title", "Keyboard")
	m.Put("keyboard_placeholder", "Type here...")
	m.Put("keyboard_hint", "Use your phone keyboard: the text appears on the TV as you type.")
	m.Put("open_keyboard", "Open keyboard")
	m.Put("space", "Space")
	m.Put("send_text", "Send text to the TV")
	m.Put("send", "Send")
	'mirror
	m.Put("mirror_title", "Mirror screen")
	m.Put("mirror_loading", "Getting the TV image...")
	m.Put("mirror_hint", "Tap or swipe on the image to control the TV.")
	m.Put("mirror_connect_first", "Connect to the TV first.")
	m.Put("mirror_error", "Could not read the TV screen.")
	'files
	m.Put("files_title", "Files on the TV")
	m.Put("files_loading", "Loading...")
	m.Put("files_empty", "Empty folder")
	m.Put("files_upload", "Send file")
	m.Put("files_up", "Up")
	m.Put("files_refresh", "Refresh")
	m.Put("files_downloading", "Downloading {0}... {1}")
	m.Put("files_uploading", "Sending {0}... {1}")
	m.Put("files_saved", "Saved: {0}")
	m.Put("files_sent", "Sent to the TV: {0}")
	m.Put("files_failed", "Transfer failed: {0}")
	m.Put("files_list_failed", "Could not open the folder: {0}")
	m.Put("files_hint_mobile", "Tap a folder to open it · tap a file to save it on the phone · long press for more options.")
	m.Put("files_upload_target", "Files are sent to the open folder: {0}")
	m.Put("files_new_folder", "New folder")
	m.Put("files_folder_name", "Folder name")
	m.Put("files_rename", "Rename")
	m.Put("files_options", "Options")
	m.Put("files_done", "Done")
	m.Put("files_op_failed", "Could not complete: {0}")
	m.Put("files_invalid_name", "Invalid name")
	m.Put("files_select_one", "Select one item")
	m.Put("cancel", "Cancel")
	m.Put("ok", "OK")
	m.Put("files_pc", "Computer")
	m.Put("files_tv", "TV")
	m.Put("files_to_tv", "Send to TV")
	m.Put("files_to_pc", "Download")
	m.Put("files_delete", "Delete")
	m.Put("files_choose_folder", "Choose folder")
	m.Put("files_drop_hint", "Drop files here to send them to the TV")
	m.Put("files_delete_confirm", "Delete {0} from the TV?")
	'apps
	m.Put("apps_title", "Apps on the TV")
	m.Put("apps_show_system", "System apps")
	m.Put("apps_open", "Open")
	m.Put("apps_stop", "Force stop")
	m.Put("apps_uninstall", "Uninstall")
	m.Put("apps_install", "Install APK")
	m.Put("apps_installing", "Installing {0}... {1}")
	m.Put("apps_installed", "Installed: {0}")
	m.Put("apps_install_failed", "Install failed: {0}")
	m.Put("apps_uninstall_confirm", "Uninstall {0}?")
	m.Put("apps_count", "{0} apps")
	m.Put("apps_drop_hint", "Drop an APK here to install it")
	'tools
	m.Put("tools_mirror", "Mirror and control (scrcpy)")
	m.Put("tools_mirror_hint", "Opens the TV screen in a window. Mouse and keyboard control the TV directly.")
	m.Put("tools_scrcpy_folder", "scrcpy folder: {0}")
	m.Put("tools_scrcpy_path", "Uses scrcpy from the PATH")
	m.Put("tools_choose", "Choose...")
	m.Put("tools_open_mirror", "Open mirror")
	m.Put("tools_screen_off", "Turn TV screen off")
	m.Put("tools_on_top", "Always on top")
	m.Put("tools_scrcpy_failed", "Could not start scrcpy: {0}")
	m.Put("tools_screenshot", "Screenshot")
	m.Put("tools_take_screenshot", "Take screenshot")
	m.Put("tools_screenshot_saved", "Screenshot saved: {0}")
	m.Put("tools_record", "Screen recording")
	m.Put("tools_record_start", "Start recording")
	m.Put("tools_record_stop", "Stop and save")
	m.Put("tools_recording", "Recording... (max. 3 minutes)")
	m.Put("tools_record_saved", "Recording saved: {0}")
	m.Put("tools_open_folder", "Open folder")
	m.Put("shortcuts", "Keyboard: arrows = D-pad · Enter = OK · Esc = Back · Home · +/- = volume · M = mute · Space = play/pause")
	m.Put("vol", "VOL")
	m.Put("ch", "CH")
End Sub

Private Sub LoadPortuguese
	Dim m As Map = texts
	m.Put("app_title", "Comando Smart TV")
	m.Put("language", "Idioma")
	m.Put("language_auto", "Automático (dispositivo)")
	m.Put("tab_home", "Comando")
	m.Put("tab_mouse", "Touchpad")
	m.Put("tool_keyboard", "Escrever na TV")
	m.Put("tool_files", "Enviar e guardar ficheiros")
	m.Put("tool_mirror", "Ver e tocar no ecrã da TV")
	m.Put("tool_marquee", "Texto a passar na TV")
	m.Put("tool_tv", "Procurar na rede ou escrever o IP")
	m.Put("tab_keyboard", "Teclado")
	m.Put("tab_files", "Ficheiros")
	m.Put("tab_mirror", "Espelhar")
	m.Put("tab_apps", "Apps")
	m.Put("tab_tools", "Ferramentas")
	m.Put("tab_screen", "Ecrã")
	m.Put("tab_about", "Sobre")
	m.Put("tab_marquee", "Letreiro")
	m.Put("marquee_title", "Letreiro na TV")
	m.Put("marquee_placeholder", "Escreva o texto para mostrar na TV...")
	m.Put("marquee_speed", "Velocidade: {0}")
	m.Put("marquee_size", "Tamanho do texto: {0}% do ecrã")
	m.Put("marquee_text_color", "Cor do texto")
	m.Put("marquee_back_color", "Fundo")
	m.Put("marquee_font", "Tipo de letra")
	m.Put("marquee_left", "Para a esquerda")
	m.Put("marquee_right", "Para a direita")
	m.Put("marquee_repeat", "Repetir")
	m.Put("marquee_once", "Uma vez")
	m.Put("marquee_close", "Fechar na TV")
	m.Put("marquee_preview", "PRÉ-VISUALIZAÇÃO")
	m.Put("marquee_hint", "O texto passa em ecrã inteiro na TV. Na primeira vez, a app é instalada na TV automaticamente.")
	m.Put("marquee_empty", "Escreva um texto primeiro")
	m.Put("marquee_sent", "Enviado para a TV")
	m.Put("marquee_installing", "A instalar o Letreiro na TV... {0}")
	m.Put("marquee_installed", "Letreiro instalado na TV")
	m.Put("marquee_install_failed", "Não foi possível instalar na TV: {0}")
	m.Put("marquee_no_apk", "Compile primeiro o projecto Android (B4A), ou escolha o APK.")
	m.Put("marquee_apk", "APK: {0}")
	m.Put("marquee_choose_apk", "Escolher APK")
	m.Put("marquee_reinstall", "Instalar na TV")
	m.Put("marquee_debug_apk", "Compilação Debug: na TV precisa do IDE e não abre. Compile em Release e instale de novo.")
	m.Put("marquee_waiting", "Letreiro - à espera de texto do comando")
	m.Put("about_version", "Versão {0}")
	m.Put("about_portfolio", "Portefólio do programador")
	m.Put("about_privacy", "Política de privacidade")
	m.Put("about_report", "Comunicar um problema")
	m.Put("about_author", "Desenvolvido por {0}, {1}.")
	m.Put("about_local", "Sem conta e sem publicidade. A aplicação só comunica com a sua TV, no seu Wi-Fi.")
	m.Put("tab_settings", "Definições")
	m.Put("theme", "Tema")
	m.Put("theme_auto", "Automático")
	m.Put("theme_hint", "Cores da aplicação.")
	m.Put("language_hint", "Idioma da aplicação.")
	m.Put("about_icons", "Ícones: Material Icons (Apache 2.0)")
	m.Put("theme_light", "Claro")
	m.Put("theme_dark", "Escuro")
	m.Put("screen_fps", "{0} fps")
	m.Put("screen_hint", "Clique = toque · arrastar = deslizar · botão direito = Voltar · roda = scroll · escreva para digitar")
	m.Put("screen_smooth", "Vídeo fluido (scrcpy)")
	m.Put("choose_tv", "Escolher TV")
	m.Put("connecting", "A ligar...")
	m.Put("picker_title", "Ligar à TV")
	m.Put("devices_title", "TVs na rede")
	m.Put("scanning", "A procurar TVs na rede Wi-Fi...")
	m.Put("no_tv_found", "Nenhuma TV encontrada. Confirme o Wi-Fi e a depuração ADB na TV.")
	m.Put("one_tv_found", "1 TV encontrada. Toque para ligar.")
	m.Put("many_tvs_found", "{0} TVs encontradas. Toque para ligar.")
	m.Put("scan_again", "Procurar novamente")
	m.Put("manual_ip_hint", "IP manual (ex: 192.168.1.132)")
	m.Put("connect", "Ligar")
	m.Put("disconnect", "Desligar")
	m.Put("close", "Fechar")
	m.Put("enter_ip", "Escreva o IP da TV")
	m.Put("connecting_to", "A ligar a {0} ({1})...")
	m.Put("connected_to", "Ligado a {0}")
	m.Put("auth_prompt", "Na TV, aceite o pedido de depuração (Permitir sempre)")
	m.Put("auth_refused", "A TV recusou a autorização")
	m.Put("connection_lost", "Ligação perdida (a TV pode ter sido desligada)")
	m.Put("cannot_connect", "Não foi possível ligar a {0}")
	m.Put("not_connected", "Sem ligação à TV")
	m.Put("default_tv_name", "TV Android")
	m.Put("tv_with_ip", "TV {0}")
	m.Put("svc_adb", "ADB")
	m.Put("svc_adb_tls", "Depuração sem fios")
	m.Put("svc_atv", "Comando Android TV")
	m.Put("needs_pairing", "Esta TV só oferece {0}, que precisa de emparelhamento. O emparelhamento chega na próxima versão - por agora active o ADB por rede (porta 5555) na TV.")
	m.Put("touchpad_title", "Touchpad")
	m.Put("touchpad_hint", "Deslize para mover" & CRLF & "Toque = OK · Toque longo = Voltar")
	m.Put("keyboard_title", "Teclado")
	m.Put("keyboard_placeholder", "Escreva aqui...")
	m.Put("keyboard_hint", "Use o teclado do telemóvel: o texto aparece na TV enquanto escreve.")
	m.Put("open_keyboard", "Abrir teclado")
	m.Put("space", "Espaço")
	m.Put("send_text", "Enviar texto para a TV")
	m.Put("send", "Enviar")
	m.Put("mirror_title", "Espelhar ecrã")
	m.Put("mirror_loading", "A obter imagem da TV...")
	m.Put("mirror_hint", "Toque ou deslize na imagem para controlar a TV.")
	m.Put("mirror_connect_first", "Ligue-se primeiro à TV.")
	m.Put("mirror_error", "Não foi possível ler o ecrã da TV.")
	m.Put("files_title", "Ficheiros da TV")
	m.Put("files_loading", "A carregar...")
	m.Put("files_empty", "Pasta vazia")
	m.Put("files_upload", "Enviar ficheiro")
	m.Put("files_up", "Subir")
	m.Put("files_refresh", "Actualizar")
	m.Put("files_downloading", "A transferir {0}... {1}")
	m.Put("files_uploading", "A enviar {0}... {1}")
	m.Put("files_saved", "Guardado: {0}")
	m.Put("files_sent", "Enviado para a TV: {0}")
	m.Put("files_failed", "A transferência falhou: {0}")
	m.Put("files_list_failed", "Não foi possível abrir a pasta: {0}")
	m.Put("files_hint_mobile", "Toque numa pasta para a abrir · num ficheiro para o guardar no telemóvel · toque longo para mais opções.")
	m.Put("files_upload_target", "Os ficheiros são enviados para a pasta aberta: {0}")
	m.Put("files_new_folder", "Nova pasta")
	m.Put("files_folder_name", "Nome da pasta")
	m.Put("files_rename", "Mudar nome")
	m.Put("files_options", "Opções")
	m.Put("files_done", "Feito")
	m.Put("files_op_failed", "Não foi possível concluir: {0}")
	m.Put("files_invalid_name", "Nome inválido")
	m.Put("files_select_one", "Seleccione um item")
	m.Put("cancel", "Cancelar")
	m.Put("ok", "OK")
	m.Put("files_pc", "Computador")
	m.Put("files_tv", "TV")
	m.Put("files_to_tv", "Enviar para a TV")
	m.Put("files_to_pc", "Transferir")
	m.Put("files_delete", "Apagar")
	m.Put("files_choose_folder", "Escolher pasta")
	m.Put("files_drop_hint", "Largue ficheiros aqui para os enviar para a TV")
	m.Put("files_delete_confirm", "Apagar {0} da TV?")
	m.Put("apps_title", "Apps da TV")
	m.Put("apps_show_system", "Apps do sistema")
	m.Put("apps_open", "Abrir")
	m.Put("apps_stop", "Forçar paragem")
	m.Put("apps_uninstall", "Desinstalar")
	m.Put("apps_install", "Instalar APK")
	m.Put("apps_installing", "A instalar {0}... {1}")
	m.Put("apps_installed", "Instalado: {0}")
	m.Put("apps_install_failed", "A instalação falhou: {0}")
	m.Put("apps_uninstall_confirm", "Desinstalar {0}?")
	m.Put("apps_count", "{0} apps")
	m.Put("apps_drop_hint", "Largue um APK aqui para o instalar")
	m.Put("tools_mirror", "Espelhar e controlar (scrcpy)")
	m.Put("tools_mirror_hint", "Abre o ecrã da TV numa janela. O rato e o teclado controlam a TV directamente.")
	m.Put("tools_scrcpy_folder", "Pasta do scrcpy: {0}")
	m.Put("tools_scrcpy_path", "Usa o scrcpy do PATH")
	m.Put("tools_choose", "Escolher...")
	m.Put("tools_open_mirror", "Abrir espelho")
	m.Put("tools_screen_off", "Desligar ecrã da TV")
	m.Put("tools_on_top", "Sempre por cima")
	m.Put("tools_scrcpy_failed", "Não foi possível abrir o scrcpy: {0}")
	m.Put("tools_screenshot", "Captura de ecrã")
	m.Put("tools_take_screenshot", "Capturar ecrã")
	m.Put("tools_screenshot_saved", "Captura guardada: {0}")
	m.Put("tools_record", "Gravação do ecrã")
	m.Put("tools_record_start", "Começar a gravar")
	m.Put("tools_record_stop", "Parar e guardar")
	m.Put("tools_recording", "A gravar... (máx. 3 minutos)")
	m.Put("tools_record_saved", "Gravação guardada: {0}")
	m.Put("tools_open_folder", "Abrir pasta")
	m.Put("shortcuts", "Teclado: setas = direccional · Enter = OK · Esc = Voltar · Home · +/- = volume · M = silêncio · Espaço = play/pausa")
	m.Put("vol", "VOL")
	m.Put("ch", "CH")
End Sub
