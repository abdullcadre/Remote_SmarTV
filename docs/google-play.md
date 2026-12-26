# Smart TV Remote on Google Play

Published on 26 December 2026: https://play.google.com/store/apps/details?id=com.abdullcadre.smarttvremote

Texts, images and answers for Play Console. Package: `com.abdullcadre.smarttvremote`.

## Before publishing

- [x] Delete the old fonts from the computer: `B4A/Files/dotline_*.ttf` and `B4J/Files/dotline_*.ttf`. B4A puts everything in `Files` in the app, even what is not in the project.
- [ ] Compile in *Release* and test on a phone and on a real TV.
- [x] Take the phone screenshots, with `B4A/capture-store.ps1`.
- [x] In Play Console, turn off *automatic protection* for this app. It stops copies that were not installed by Google Play, and the Marquee on the TV is one of them.

## Images

They are in [`docs/play-store`](play-store).

| Image | File | Size |
|---|---|---|
| App icon | `icon-512.png` | 512 × 512, PNG |
| Feature graphic | `feature-graphic-1024x500.png` | 1024 × 500, PNG without transparency |
| Phone screenshots | `phone-1.png` to `phone-7.png` | 1080 × 1920 |

### Alt text

| Image | Text |
|---|---|
| App icon | Smart TV Remote icon: a white remote sending a signal, on a red background |
| Feature graphic | The words Your phone is the remote of your TV, beside a TV and a phone with the remote |

## English (United States), en-US

**App name**

```text
Smart TV Remote: Wi-Fi Control
```

**Short description**

```text
Your phone as the remote of an Android TV: touchpad, keyboard, files, marquee.
```

**Full description**

```text
Smart TV Remote turns your phone into the remote of your Android TV. The phone and the TV talk directly over your Wi-Fi, with no account and no ads.

WHAT YOU CAN DO
• Remote: D-pad, numbers, volume, channels, home, back, play and pause.
• Touchpad: swipe to move, tap to choose, hold to go back.
• Keyboard: type on the phone and the text appears on the TV.
• Files: browse the TV, send files from the phone and save the ones on the TV.
• TV screen: see the TV on the phone and touch the picture to control it.
• Marquee: a text scrolling full screen on the TV, with your colours, size and speed.

SET UP THE TV ONCE
1. On the TV, in Settings, Device preferences, About, press Build 7 times.
2. In Developer options, turn on USB debugging or Network debugging.
3. Open the app on the same Wi-Fi. When the TV asks to allow debugging, tick Always allow and press OK.

GOOD TO KNOW
• It works with Android TV and Google TV that accept network debugging on port 5555.
• TVs that only offer wireless debugging with a code are not supported yet.
• The Marquee installs this same app on the TV the first time you use it. The rest needs nothing on the TV.
• Debugging gives control of the TV. Turn it on only on networks you trust.
• Some TVs ignore certain buttons.

The app is in English and Portuguese, with a light and a dark theme. It is not affiliated with the makers of the TVs or of the apps it opens.

Questions or problems: abdullcadre@gmail.com
```

## Portuguese (Portugal), pt-PT

**App name**

```text
Smart TV Remote: Comando Wi-Fi
```

**Short description**

```text
O telemóvel como comando da TV Android: touchpad, teclado, ficheiros, letreiro.
```

**Full description**

```text
O Smart TV Remote transforma o telemóvel no comando da sua TV Android. O telemóvel e a TV comunicam directamente pelo Wi-Fi, sem conta e sem publicidade.

O QUE PODE FAZER
• Comando: direccional, números, volume, canais, início, voltar, reproduzir e pausar.
• Touchpad: deslize para mover, toque para escolher, mantenha premido para voltar.
• Teclado: escreva no telemóvel e o texto aparece na TV.
• Ficheiros: veja as pastas da TV, envie ficheiros do telemóvel e guarde os da TV.
• Ecrã da TV: veja a TV no telemóvel e toque na imagem para a controlar.
• Letreiro: um texto a passar em ecrã inteiro na TV, com a cor, o tamanho e a velocidade que escolher.

PREPARE A TV UMA SÓ VEZ
1. Na TV, em Definições, Preferências do dispositivo, Acerca de, carregue 7 vezes em Compilação (Build).
2. Em Opções de programador, active a Depuração USB ou a Depuração por rede.
3. Abra a aplicação no mesmo Wi-Fi. Quando a TV perguntar se permite a depuração, marque Permitir sempre e carregue em OK.

BOM SABER
• Funciona com Android TV e Google TV que aceitam a depuração por rede na porta 5555.
• As TVs que só oferecem a depuração sem fios com código ainda não são suportadas.
• O Letreiro instala esta mesma aplicação na TV na primeira vez que o usar. O resto não precisa de nada na TV.
• A depuração dá controlo da TV. Ligue-a só em redes de confiança.
• Algumas TVs ignoram certos botões.

A aplicação está em português e inglês, com tema claro e escuro. Não tem ligação aos fabricantes das TVs nem das aplicações que abre.

Dúvidas ou problemas: abdullcadre@gmail.com
```

## Release notes

```text
<en-US>
First version on Google Play: remote, touchpad, keyboard, files, TV screen and marquee, with a light and a dark theme.
</en-US>
<pt-PT>
Primeira versão na Google Play: comando, touchpad, teclado, ficheiros, ecrã da TV e letreiro, com tema claro e escuro.
</pt-PT>
```

## Store settings

| Field | Answer |
|---|---|
| App or game | App |
| Category | Tools |
| Price | Free. A free app cannot be changed to paid later |
| Email | abdullcadre@gmail.com |
| Website | https://abdullcadre.github.io/smarttvremote/en/ |
| Privacy policy | https://abdullcadre.github.io/smarttvremote/en/privacy.html |

## App content

| Form | Answer |
|---|---|
| App access | No account is needed, but the functions need an Android TV on the same Wi-Fi with network debugging on. Explain this to the reviewers and give a video if they ask |
| Ads | No ads |
| Content rating | Utility app. No violence, sexual content, gambling, drugs, user chat or shared location |
| Target audience | 18 and over |
| Data safety: collects or shares user data | No. The app talks only to the TV of the user, on the local network, and nothing is sent to the developer |
| Advertising ID | Not used |
| Government, financial or health app | No |
| News app | No |

The Marquee installs the app on the TV through ADB. Say so in the review notes, because reviewers may ask why the app handles an APK.

## App bundle

1. In B4A, use *Tools > Private Sign Key* and load the keystore.
2. Select *Release* and use *Project > Build App Bundle*. The file is `B4A/Objects/SmartTVRemote.aab`.
3. For each new upload, increase `VersionCode`. Play refuses a number that was already used.
4. In *App signing*, keep the key generated by Google.
5. Install the version of internal testing and use the Marquee once. The store delivers the app in parts and the phone sends all of them to the TV.
6. If the TV already has a copy with another signature, uninstall it there first: `adb shell pm uninstall com.abdullcadre.smarttvremote`.
