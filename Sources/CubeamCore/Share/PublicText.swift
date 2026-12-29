// Made by scripts/make-atlas.py on 2026-12-28. Do not edit by hand.
// From homebrew-cask, https://github.com/Homebrew/homebrew-cask, under the BSD 2-Clause License (docs/licenses/homebrew-cask.txt).
enum PublicText {
    /// Apps that are public but not in the atlas, written like there. Only for naming them in the data that is sent.
    static let rest = #"""
ag.zigz.gitfinder.gitfindersync	GitFinder	
ai.artcraft.app	ArtCraft	Library/Logs/ai.artcraft.app
ai.codestory.sidecar	Aide	Library/Application Support/Aide
ai.elementlabs.bionic.helper,ai.elementlabs.bionic.office-document-preview	Bionic|LM Studio Bionic	Library/Application Support/Bionic|Library/Logs/Bionic
ai.elementlabs.lmstudio.helper	LM Studio	Library/Application Support/LM Studio|Library/Logs/LM Studio
ai.krisp.krispmac,ai.krisp.krispmac.launchhelper	Krisp	Library/Application Support/krisp
ai.msty.handy.quickaction,ai.msty.handy.share,ai.msty.handy.widgets	Msty Handy	Library/Application Support/MstyHandy
ai.orcasheets.orcasheets	orcasheets|OrcaSheets	Library/Application Support/OrcaSheets
ai.perplexity.macv3.perplexityd,ai.perplexity.macv3.perplexityrichnotification,group.ai.perplexity.app	Perplexity|Perplexity AI	Library/Caches/SentryCrash/Perplexity
ai.plaud.desktop.plaud.helper.renderer,ai.plaud.desktop.plaud.helper.renderer-com.liteav.storage.global	Plaud	Library/Application Support/Plaud
ai.storyteller.loopcraft.nightly	LoopCraft Nightly|LoopCraft	
ai.unsloth.studio	Unsloth|Unsloth Desktop	.unsloth/studio
ai.vcam.desktop,vcam.ai	VCam	Library/Application Support/VCam
amneziavpn.org,com.yourcompany.amneziavpn,org.amneziavpn.amneziavpn	Amnezia VPN	Library/Preferences/AmneziaVPN.plist
antlab.antconc	AntConc	Library/Preferences/AntConc.plist
app.degr.degr	degr	Library/Application Support/degr
app.elpass.macos.group	Elpass	Library/Logs/app.elpass.macos
app.fif7y.pelmet.items.alwayshidden,app.fif7y.pelmet.items.hidden	Dimble	Library/Logs/Dimble
app.glaze.macos.main	Glaze	Library/Logs/app.glaze.macos.*
app.greensignal.app	GreenSignal	
app.jamulussoftware.jamulus	Jamulus|JamulusServer	
app.keyecho.keyecho	KeyEcho	
app.khuaplayer.khuaplayer.quicklook	Khua|Khua Player	Library/Logs/KhuaPlayer
app.kreya	Kreya	Library/Application Support/Kreya
app.leo1oel.lattice	Lattice	Library/Logs/app.leo1oel.researchwriter
app.letteropener,app.letteropener.agent,app.letteropener.softwareupdate,com.restoroot.letter-opener,com.restoroot.letter-opener.quicklook-extension	Letter Opener	
app.longplay.longplay,group.app.longplay.longplay	Longplay	
app.loshadki.openinjsexecutor	OpenIn	
app.lunasea.lunasea	LunaSea	
app.luxury-yacht.desktop	Luxury Yacht	Library/Application Support/luxury-yacht
app.mmhmm.hybrid	mmhmm Desktop	Library/Application Support/mmhmm|Library/Caches/mmhmm
app.rive.editor	Rive	
app.rowel.desktop	Rowel	Library/Logs/app.rowel.desktop
app.seam	Seam	Library/Logs/Seam
app.soulver.mac.quicklookinspotlight	Soulver 3|Soulver	Library/Application Support/Soulver 3
app.spokenly.revenuecat	Spokenly	Library/Application Support/Spokenly
app.triggerflo.triggerflotimerwidget	TriggerFlo	
app.tuple.app-launchatloginhelper,app.tuple.app.web,app.tuple.log,app.tuple.webcam-capturer	Tuple	Library/Application Support/Tuple|Library/Caches/com.crashlytics.data/app.tuple.app|Library/Caches/io.fabric.sdk.mac.data/app.tuple.app
app.uniclipboard.desktop-upgrade-backups,app.uniclipboard.desktop.ui	UniClipboard	Library/Logs/app.uniclipboard.desktop
app.utterly.utterly.app	Utterly	
app.wallpapermachine.wallpaper-extension	WallpaperMachine	Library/Application Support/WallpaperMachine
app.zen-browser.zen,org.mozilla.com.zen.browser	Zen|Zen Browser	Library/Application Support/Zen|Library/Caches/Mozilla|Library/Caches/Mozilla/updates/Applications/Zen|Library/Caches/Mozilla/updates/Applications/Zen Browser|Library/Caches/Zen
application.com.roldanjr.pomatez	Pomatez	Library/Application Support/pomatez|Library/Logs/pomatez
archiveweb.page	ArchiveWeb.page	Library/Logs/ArchiveWeb.page
as.wiki.qaq.kimis	Kimis	
at.co.vsl.viennaassistant	Vienna Assistant	Library/Preferences/at.co.vsl.Vienna Assistant.plist
at.eggerapps.mdbviewer	MDB ACCDB Viewer|MDB/ACCDB Viewer	
at.eternalstorms.yoink-demo,group.at.eternalstorms.yoink	Yoink	
at.obdev.littlesnitchhelper	Little Snitch	Library/Application Support/Little Snitch|Library/Logs/Little Snitch Agent.log|Library/Logs/Little Snitch Helper.log|Library/Logs/Little Snitch Installer.log|Library/Logs/Little Snitch Network Monitor.log
at.obdev.microsnitchopenatloginhelper	Micro Snitch	Library/Application Support/Micro Snitch|Library/Logs/Micro Snitch.log
at.studio.asidekeystone	Aside	.aside|Library/Application Support/Aside|Library/Aside|Library/Caches/Aside|Library/Caches/aside-memory
ay8ub8ktux.blip,net.blip.macos.preview-provider,net.blip.macos.share	Blip|blip	
backert.spotifymain.spotifywidget	SpotifyMain|Spotify4BigSur	
battle.net,net.battle,net.battle.app,net.battle.authenticator.prefs,net.battle.bootstrapper,net.battle.identity.prefs,net.battle.net.app,net.battnet.battle	Blizzard Battle.net	
be.eid.beidtoken.app,be.fedict.beidtoken.beidtokenapp	Belgian eID Middleware	
beast.app.beauti.beauti,beastfx.app.beast.beastmain,viz.densitree	BEAST2	Library/Application Support/BEAST|Library/Preferences/tracer.plist
beersmith-llc.beersmith	BeerSmith4|BeerSmith	Library/Application Support/BeerSmith.*
br.com.damascenorafael.reminders-menubar-launcher,br.com.damascenorafael.reminderslauncher	Reminders MenuBar	
brain.fm	Brain.fm	
brightvpn.com.perr,brightvpn.com.perr_once	BrightVPN|Bright VPN	Library/Application Support/BrightVPN
bugsnag-shared-com.amazon.kpr4,com.amazon.kpr4	Kindle Previewer	Library/Application Support/Kindle Previewer 4
bugsnag-shared-com.bohemiancoding.sketch3	Sketch	Library/Autosave Information/com.bohemiancoding.sketch3.plist|Library/Caches/com.plausiblelabs.crashreporter.data/com.bohemiancoding.sketch3|Library/Logs/com.bohemiancoding.sketch3
bugsnag-shared-com.bohemiancoding.sketch3.beta	Sketch Beta|Sketch	Library/Application Support/Sketch Beta|Library/Caches/com.plausiblelabs.crashreporter.data/com.bohemiancoding.sketch3.beta|Library/Logs/com.bohemiancoding.sketch3.beta
bugsnag-shared-com.georgseifert.glyphs4	Glyphs 4|Glyphs	Library/Application Support/Glyphs|Library/Application Support/Glyphs 4
bugsnag-shared-com.goodsnooze.vivid	Vivid	Library/Application Support/Vivid
bugsnag-shared-com.nssurge.surge-mac	Surge	Library/Application Support/com.bugsnag.Bugsnag/com.nssurge.surge-mac|Library/Application Support/Surge|Library/Logs/Surge
bugsnag-shared-com.renewedvision.propresenter	ProPresenter	Library/Application Support/RenewedVision|Library/Application Support/RenewedVision/ProPresenter22|Library/Caches/KSCrashReports|Library/Caches/KSCrashReports/ProPresenter 22|Library/Caches/Sessions|Library/Caches/Sessions/ProPresenter 22
bugsnag-shared-com.renewedvision.pvp	ProVideoPlayer	
bugsnag-shared-com.renewedvision.scoreboard	ProScoreboard	
bugsnag-shared-com.ticktick.task.mac	TickTick	Library/Caches/TickTick
bugsnag-shared-im.manico.manico	Manico	Library/Application Support/Manico
bugsnag-shared-name.guoc.spacelauncher	SpaceLauncher	Library/Application Support/SpaceLauncher
bugsnag-shared-se.eastwest.f-bar	F-Bar	Library/Application Support/F-Bar
ca.michelf.gammacontrol	Gamma Control	
ca.psiphon.conduit	Conduit|Psiphon Conduit	
caldigit.caldigit-docking-station-utility	CalDigit Thunderbolt Docking Station Utility	
calibre-ebook.com	calibre	Library/Caches/calibre|Library/Preferences/calibre
cc.ffitch.shottr-launchatloginhelper	Shottr	
cc.ggbond.mactools.right-click.finder-sync	MacTools	Library/Application Support/MacTools
cc.prettyclean.prettyclean	PrettyClean	Library/Logs/PrettyClean
celve.peninsula	Peninsula	
ch.cern.cernbox,ch.cern.cernbox.findersyncext	CERNBox Client	Library/Preferences/cernbox
ch.manderim.bit-fiddle	Bit Fiddle	
ch.protonvpn	ProtonVPN	Library/Application Support/ProtonVPN|Library/Caches/SentryCrash/ProtonVPN|Library/Logs/ProtonVPN.log
ch.swisscom.mycloud.desktop,ch.swisscom.mycloud.desktop.finder	Swisscom myCloud Desktop	Library/Application Support/myCloudDesktop
chat.rocket.electron,rocket.chat	Rocket.Chat	Library/Logs/Rocket.Chat
cisco-systems.spark,com.cisco.webex.cisco-webex-start.cwssafariextension,com.webex.meetingmanager,group.com.cisco.webex.meetings	Webex	Library/Application Support/Cisco Spark|Library/Application Support/Cisco Webex Launcher|Library/Application Support/Cisco/WebEx Meetings|Library/Application Support/WebEx Folder|Library/Application Support/Webex Meetings|Library/Logs/SparkMacDesktop|Library/Logs/Webex Meetings|Library/Logs/webexmta
citrix.servicerecords,com.citrix.authmanager,com.citrix.citrixreceiverlauncher,com.citrix.hdxrtcengine,com.citrix.receiver,com.citrix.receiver.nomas,com.citrix.receiver.nomas.quickaccessextension,com.citrix.receiverhelper,com.citrix.receiverupdater	Citrix Workspace	Library/Application Support/Citrix|Library/Application Support/Citrix Receiver|Library/Application Support/Citrix Workspace|Library/Logs/Citrix Workspace
clickchartscounts.txt	ClickCharts	Library/Application Support/ClickCharts|Library/Application Support/ClickChartsSubStatAbort
cn.com.10jqka.macstock,cn.com.10jqka.macstock.widget	同花顺|Straight Flush	
cn.crossdesk.app	CrossDesk	.cache/CrossDesk|.config/CrossDesk|Library/Logs/CrossDesk
cn.leaves.keyboardholderlaunchhelper	KeyboardHolder	Library/Caches/com.plausiblelabs.crashreporter.data/cn.leaves.KeyboardHolder|Library/Logs/cn.leaves.KeyboardHolder
cn.quickapp.studio	QuickApp Studio	.快应用开发工具
cn.saltpi.app.aria2helper,cn.saltpi.app.ariax.extension,group.cn.saltpi.app.ariax	AriaX	
cn.trae	Trae CN	.trae-cn|Library/Application Support/Trae CN
cn.wch.ch34xvcpdriver	WCH USB serial driver for CH340/CH341/CH342/CH343/CH344/CH9101/CH9102/CH9103/CH9143	
co.anomaly.opencode,rune-opencode.stable	OpenCode	Library/Logs/ai.opencode.desktop|Library/Logs/opencode-rune.stable
co.boxyapp.gmail	Boxy for Gmail|Boxy for Calendar|Boxy for Keep|Boxy for Contacts|Boxy Suite	
co.bytemail.bytemail.widgets	ByteMail	Library/Application Support/ByteMail|Library/Caches/ByteMail|Library/Logs/ByteMail
co.fluder.fsnotes,co.fluder.fsnotes.share	FSNotes	
co.gikken.mate,co.twopeople.mate,com.twopeoplesoftware.instanttranslate-nomas.mate-translate-safari	Mate Translate	
co.latentco.aphera.quicklook	Aphera	Library/Application Support/Aphera
co.supershort.backglow.control	Backglow	
codes.rambo.airbuddy.bluetoothclassicservice,codes.rambo.aircore	AirBuddy	Library/Application Support/AirBuddy|Library/SyncedPreferences/codes.rambo.AirBuddy.plist
com.1password,com.1password.1password-launcher,com.1password.browser-helper,com.1password.browser-support,com.agilebits	1Password	Library/Application Support/1Password|Library/Application Support/Arc/User Data/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Google/Chrome Beta/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Google/Chrome Canary/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Google/Chrome Dev/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Google/Chrome/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Microsoft Edge Beta/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Microsoft Edge Canary/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Microsoft Edge Dev/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Microsoft Edge/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Mozilla/NativeMessagingHosts/com.1password.1password.json|Library/Application Support/Vivaldi/NativeMessagingHosts/com.1password.1password.json|Library/Logs/1Password
com.21cn.cloud-dist	天翼云盘|Cloud189	Library/Logs/天翼云盘|Library/Preferences/21cn.cloud.dist.plist
com.2x.client.mac	Parallels Client	
com.8bitdo.ultimatev2	8BitDo Ultimate Software V2	
com.aaa.windscribe.windscribe,com.windscribe.gui.macos,com.windscribe.helper.macos,com.windscribe.launcher.macos,com.windscribe.windscribe2	Windscribe	Library/Application Support/Windscribe
com.abbyy.finereader.pdf	ABBYY FineReader PDF	Library/Application Support/ABBYY
com.abhishek.clocker.prefs	Clocker	
com.abueammar.tinycast.beta.dictation,com.tinycast.app.beta.dictation	Tinycast Beta	.config/tinycast-beta|Library/Caches/ClipboardTextHelper
com.abueammar.tinycast.dictation,com.tinycast.app.dictation	Tinycast	.config/tinycast|Library/Caches/ClipboardTextHelper
com.acronis.cyberprotecthomeoffice,com.acronis.cyberprotecthomeoffice.findersyncext,com.acronis.cyberprotecthomeoffice.help,com.acronis.cyberprotecthomeoffice.monitor,com.acronis.escyberprotect	Acronis True Image	Library/Application Support/Acronis|Library/Logs/Acronis
com.actualtechnologies.odbcmanager	Actual ODBC Driver Pack	Library/Application Support/Actual ODBC|Library/Logs/Actual_iODBC_Installer.log
com.adguard,com.adguard.adguard,com.adguard.mac,com.adguard.mac.adguard	AdGuard	Library/Application Support/Adguard|Library/Logs/Adguard
com.adguard.mac.adguard.loginhelper,com.adguard.mac.adguard.pac,com.adguard.mac.adguard.safari-assistant,com.adguard.mac.adguard.tun-helper	Adguard	Library/Application Support/Adguard|Library/Logs/Adguard
com.adguard.mac.vpn,com.adguard.mac.vpn.launchatlogin	AdGuard VPN	
com.adobe.acc.adobecreativecloud,com.adobe.accmac,com.adobe.accmac.accfindersync	Adobe Creative Cloud	Library/Application Support/Adobe|Library/Application Support/Adobe/.adobelicnotification|Library/Application Support/Adobe/AAMUpdater|Library/Application Support/Adobe/ExtensibilityLibrary|Library/Application Support/Adobe/Extension Manager CC|Library/Application Support/Adobe/FloodGate|Library/Application Support/Adobe/OOBE|Library/Logs/Adobe|Library/Logs/AdobeDownload.log|Library/Logs/CoreSyncInstall.log|Library/Logs/CreativeCloud|Library/Preferences/Adobe/.[A-Z0-9]???????????
com.adobe.acrobat.pro,com.adobe.distiller	Adobe Acrobat Pro DC	Library/Application Support/Adobe/Acrobat|Library/Caches/Acrobat|Library/Preferences/Adobe/Acrobat
com.adobe.adobeconnect.app,com.adobe.cefconnect.app,com.adobe.cefconnect.helper.renderer	Adobe Connect	
com.adobe.adobedigitaleditions.app	Adobe Digital Editions	
com.adobe.adoberdrcef,com.adobe.adoberdrcefhelper,com.adobe.crashreporter,com.adobe.install.reader,com.adobe.reader	Adobe Acrobat Reader	Library/Application Support/Adobe/Acrobat|Library/Application Support/Adobe/AcroCef
com.adobe.air.applicationinstaller	Adobe AIR	Library/Application Support/Adobe|Library/Application Support/Adobe/AIR
com.adobe.dngconverter	Adobe DNG Converter	Library/Application Support/Adobe/CameraRaw/GPU/Adobe DNG Converter|Library/Application Support/Adobe/CameraRaw/Logs/DNG Converter Log*
com.agisoft.metashape.standard	Metashape|Agisoft Metashape Standard Edition	
com.air-music-technology.engineprime	Engine DJ Desktop	Library/Application Support/AIR Music Technology|Library/Application Support/AIR Music Technology/EnginePrime|Library/Caches/AIR Music Technology|Library/Caches/AIR Music Technology/EnginePrime
com.airwatch.mac.agent,com.ws1.hub.hubautoupdater,com.ws1.hub.mac,com.ws1.hub.mac.previewextension,com.ws1.hub.mac.ssoextension	Workspace ONE Intelligent Hub	Library/Application Support/HubExtensions|Library/Application Support/Intelligent Hub|Library/Logs/IntelligentHub|Library/WSOneLogs
com.alfaview.desktop	Alfaview	Library/Application Support/alfaview|Library/Caches/alfaview Video Conferencing Systems GmbH & Co. KG
com.alibaba.dingtalk-helper,com.alibaba.dingtalkinstaller,com.alibaba.dingtalkmac,com.alibaba.dingtalkmac.dtfindersyncext,com.alibaba.dingtalkmac.dtshareextension,com.dingtalk.mac	DingTalk	Library/Application Support/DingTalkMac|Library/Caches/DingTalk
com.alinofsoftware.alinoftimer	AS Timer	
com.alix-sarl.tripmode	TripMode	Library/Application Support/Tripmode
com.altersend.desktop.shareextension	AlterSend	Library/Application Support/AlterSend
com.amazon.clouddrive.mac.installer	Amazon Photos	Library/Application Support/Amazon Cloud Drive|Library/Application Support/Amazon Drive|Library/Logs/Amazon Cloud Drive|Library/Logs/Amazon Drive
com.amazon.codewhisperer,dev.kiro.cli	Kiro CLI	.kiro|.local/bin/kiro-cli|.local/bin/kiro-cli-chat|Library/Application Support/kiro-cli
com.amazon.kc	Kindle Create	
com.amazon.kc2	Kindle Comic Creator	.kindle
com.amazon.music,com.amazon.music-renderer	Amazon Music	Library/Application Support/Amazon Music
com.amazon.sendtokindle	Send to Kindle	Library/Application Support/Amazon/SendToKindle|Library/Logs/SendToKindleInstall.log
com.amazon.workspaces	Amazon Workspaces	Library/Application Support/Amazon Web Services/Amazon WorkSpaces
com.amazonaws.acvc.osx	AWS Client VPN	.config/AWSVPNClient
com.ameba.swiftbar-launchatloginhelper	SwiftBar	
com.ameba.trex-launchatloginhelper,trex.preferences	TRex	Library/Application Support/TRex
com.ampcode.amp.macos.share,com.ampcode.amp.macos.widgets,group.com.ampcode.amp.macos	Amp	
com.amunx.rockxy	Rockxy	
com.amunx.tracexy.community.spotlight	Tracexy	
com.analog.ltspice,com.analog.ltspice.app	LTspice	Library/Application Support/LTspice
com.aneesoft.aninstaller.cisdem-duplicatefinder,com.cisdem.duplicatefinder	Cisdem Duplicate Finder	Library/Application Support/AnInstaller/com.cisdem.duplicatefinder|Library/Logs/AnInstaller/com.cisdem.duplicatefinder
com.anthropic.aibo.macos.v2,com.anthropic.aibo.macos.widget	Aibo|Claude Duet	
com.anthropic.claudefordesktop.helper	Claude	Library/Application Support/Claude|Library/Logs/Claude
com.aodaren.inputmethod.qingg	QinggIM	Library/Application Support/Qingg
com.aone.keka.kekafinderintegration	Keka	Library/Application Support/Keka
com.app.menubarx,com.app.menubarx-helper	MenubarX	
com.apparentsoft.tricksterlauncher	Trickster	
com.apperdeck.mac.receipts.receiptsshareextension	Receipts	Library/Logs/Receipts|Library/PDF Services/Save PDF to Receipts
com.appflowy.macos	AppFlowy	
com.appgate.sdp,com.appgate.sdp.service,com.cyxtera.appgate,com.cyxtera.appgate.helper,com.cyxtera.appgate.sdp,com.cyxtera.appgate.sdp.uninstall	AppGate SDP Client for macOS	Library/Application Support/Appgate SDP|Library/Application Support/appgate-ui
com.appgroup.visualdiffer	VisualDiffer	Library/Application Support/VisualDiffer
com.appit.dockflow.licensing-admission,com.appit.dockflow.lifecycle	DockFlow	Library/Application Support/DockFlow
com.applord-gmbh.ecodmsclient,com.ecodms-gmbh.ecodmsclientarchivesettings,de.applord.ecodms-client,de.applord.ecodms-connection-manager	ecoDMS Client	Library/Preferences/com.applord-gmbh.ecoDMS - Profilemanager.plist
com.apptorium.expressions-dm	Expressions	
com.apptorium.sidenotes,com.apptorium.sidenotes-paddle.shareextension--paddle-,com.apptorium.sidenotes-paddle.widgets,com.apptorium.sidenotes.shareextension	SideNotes	Library/Application Support/SideNotes
com.aptakube.aptakube	Aptakube	Library/Logs/com.aptakube.Aptakube
com.aptonic.dropzone4.dropzone-share-extension-non-mas,com.aptonic.launchatlogin	Dropzone 4|Dropzone	Library/Application Support/Dropzone 4
com.arensx.filefillet	FileFillet	
com.arm.arm-performix	Arm Performix	Library/Application Support/Arm Performix|Library/Logs/Arm Performix
com.arobas-music.guitarpro	Guitar Pro	Library/Application Support/Arobas Music
com.arturia.arturiasoftwarecenter	Arturia Software Center	
com.aschmid.notebooks2.shareextension	Notebooks	Library/Application Support/Notebooks
com.aspera.connect,com.aspera.connect.safariextension,com.aspera.drive.sendtoextension	IBM Aspera Connect	Library/Logs/Aspera_Connect
com.astro-hq.lunadevicesetupservice	Luna Display	Library/Application Support/astropad|Library/Application Support/LunaDeviceSetupService|Library/Application Support/LunaDisplay|Library/Logs/Astropad
com.atomixproductions.virtualdj	VirtualDJ	Library/Application Support/VirtualDJ
com.atow.msgfiler,group.com.atow.msgfiler.group	MsgFiler 4|MsgFiler	
com.audinate.dante.controller,com.audinate.dante.dantecontroller	Dante Controller	Library/Application Support/Dante Controller
com.audinate.danteviaapp,com.audinate.dantevialoader	Dante Via	Library/Application Support/dante-software-license|Library/Caches/dante-software-license
com.audinate.dantevirtualsoundcard	Dante Virtual Soundcard	Library/Application Support/dante-software-license|Library/Caches/dante-software-license
com.audioroute.app	AudioRoute	Library/Application Support/AudioRoute
com.aury.owocr	OwOCR	
com.autodesk.adskidentitymanager,com.autodesk.dls.streamer.scriptapp.autodesk-fusion,com.autodesk.fusion,com.autodesk.fusion360,com.autodesk.fusion360.senddmp,com.autodesk.streamer	Autodesk Fusion 360	.config/Autodesk|Library/Application Support/Autodesk|Library/Application Support/Fusion|Library/Application Support/Fusion 360|Library/Caches/Fusion|Library/Logs/autodesk.webdeploy.streamer.log|Library/Preferences/com.autodesk.adskidentitymanager.Autodesk Identity Manager.plist|Library/Preferences/com.autodesk.EAGLE 9.7.0.plist
com.autodesk.eagle	Autodesk EAGLE	Library/Application Support/Eagle|Library/Preferences/com.autodesk.EAGLE 9.6.2.plist
com.autosubs	AutoSubs	Library/Application Support/Adobe/CEP/extensions/com.autosubs.adobe|Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility/AutoSubs|Library/Application Support/Blackmagic Design/DaVinci Resolve/Fusion/Scripts/Utility/AutoSubs.lua|Library/Logs/com.autosubs
com.avast.aafm	Avast Security	Library/Preferences/com.avast.avast!.plist
com.azureus.vuze	Vuze	Library/Application Support/Vuze
com.backblaze.bzbmenu	Backblaze	Library/Logs/BackblazeGUIInstaller
com.baidu.baiduiminstaller,com.baidu.inputmethod.baiduim	Baidu Input	Library/Application Support/BaiduInput
com.baidu.baidunetdisk-mac.findersync,group.com.baidu.baidunetdisk-mac	BaiduNetdisk_mac|Baidu NetDisk	Library/Application Support/baidunetdisk|Library/Caches/com.plausiblelabs.crashreporter.data/com.baidu.BaiduNetdisk-mac|Library/sapi|Library/sapi/wappass.baidu.com
com.barbarysoftware.pokercopilot	Poker Copilot	Library/Logs/Poker Copilot.log
com.barco.clickshare.updater	ClickShare	.clickshare|Library/Application Support/ClickShare
com.bearisdriving.bgm.app	Background Music	
com.beavernotes.beaver-notes	Beaver Notes	Library/Logs/com.beavernotes.beaver-notes
com.belightsoft.livehome3d.thumbnailprovider	Live Home 3D	Library/Application Support/Live Home 3D
com.belightsoft.printproducts,com.belightsoft.swiftpublisher5.thumbnail-extension	Swift Publisher 5|Swift Publisher	Library/Application Support/Swift Publisher 5
com.benny.findmyports-helper	Find My Ports|find-my-ports	Library/Application Support/Find My Ports
com.benvista.photozoom-pro-9.app	PhotoZoom Pro	Library/Application Support/BenVista
com.bernaferrari.colorstudio	Color Studio	
com.besher-al-maleh.fireworks	Fireworks	
com.better365.betterandbetter,group.cn.better365.betterandbetter	BetterAndBetter|Better And Better	Library/Application Support/BetterAndBetter
com.biglybt	biglybt	Library/Application Support/BiglyBT
com.bitmuse.audio	BitMuse	Library/Application Support/BitMuse|Library/Caches/BitMuse
com.bitnami.manager	XAMPP	
com.bitrixsoft.bitrix24desktop.finder-ext	Bitrix24	.bxd
com.bitwarden.desktop.autofill-extension,com.bitwarden.desktop.helper	Bitwarden	Library/Application Support/Bitwarden|Library/Logs/Bitwarden
com.bjango.istat-menus-notifications,com.bjango.istatmenus.agent,com.bjango.istatmenus.istat-menus-widget,com.bjango.istatmenus.menubar.7,com.bjango.istatmenus.status,com.bjango.istatmenus.updater,com.bjango.istatmenusagent	iStat Menus|iStats Menus	Library/Application Support/iStat Menus*|Library/Caches/iStat Menus 7|Library/Logs/iStat Menus 7
com.bjango.istat-menus-updater	iStat Menus|iStats Menus	Library/Application Support/iStat Menus|Library/Logs/iStat Menus
com.bjango.pinwheel.pinwheelpreviewer	Pinwheel	Library/Caches/Pinwheel
com.bktus.gpgfrontend.gpgfrontend	GpgFrontend	Library/Application Support/GpgFrontend|Library/Preferences/GpgFrontend|Library/Preferences/GpgFrontend.plist
com.bluebubbles.bluebubbles-server.helper,com.bluebubbles.bluebubbles-server.helper.gpu,com.bluebubbles.bluebubbles-server.helper.plugin,com.bluebubbles.bluebubbles-server.helper.renderer	BlueBubbles	Library/Application Support/@bluebubbles|Library/Application Support/bluebubbles-server|Library/Logs/@bluebubbles|Library/Logs/bluebubbles-server
com.bluestacks.appplayer,com.bluestacks.appplayer.diagnostictimestamp.txt,com.bluestacks.appplayer.savedframe,com.bluestacks.bluestacks,com.bluestacks.bluestacks-support-tool,com.now.gg.bluestacks	BlueStacks	Library/BlueStacks|Library/Caches/KSCrashReports|Library/Caches/KSCrashReports/BlueStacks|Library/Logs/BlueStacks
com.bot.pc.doubao.browser,com.bot.pc.doubao.findersyncextension	Doubao|doubao	Library/Application Support/Doubao|Library/Caches/Doubao
com.box.desktop,com.box.desktop.boxfileprovider,com.box.desktop.findersyncext,com.box.desktop.helper,com.box.desktop.ui	Box Drive	.Box_*|Library/Application Support/Box/Box|Library/Application Support/FileProvider/com.box.desktop.boxfileprovider|Library/Logs/Box/Box
com.boxcryptor.osx.rednif	Boxcryptor	Library/Application Support/Boxcryptor|Library/Logs/Boxcryptor
com.brettterpstra.marked.share	Marked	Library/Application Support/Marked|Library/Caches/Marked|Library/Logs/Marked
com.brother.pdfreaderprofree.mac.bookmarks,com.brother.pdfreaderprofree.mac.pdfreaderprodmghelper	PDF Reader Pro	
com.bsm.macos.juice,com.bsm.macos.juicehelper	Juice	
com.buhldata.wisosteuermac2027.sparkle	SteuerMac 2027|WISO Steuer 2027	Library/Application Support/BuhlData.com/WISOsteuerMac2027
com.busymac.busycal3,com.busymac.busycal3.alarm	BusyCal	
com.busymac.busycontacts,com.busymac.contacts	BusyContacts	Library/Application Support/Mail/BusyContacts
com.bytedance.inputmethod.doubaoime,com.bytedance.inputmethod.doubaoime.installer,com.bytedance.inputmethod.doubaoime.settings	Doubao Input Method	Library/Application Support/DoubaoIme
com.bzg.unite.3,group.bzg.unite.shareddata	Unite	Library/Application Support/Unite
com.c-command.eaglefiler.eaglefilershare	EagleFiler	Library/Application Support/EagleFiler|Library/Logs/EagleFiler|Library/PDF Services/Save PDF to EagleFiler
com.c-command.spamsieve.mailappextension	SpamSieve	Library/Application Support/SpamSieve|Library/Logs/SpamSieve
com.cadran.wallpaper-contrast	Cadran	Library/Application Support/Cadran
com.calibrite.ccstudio,com.x-rite.ccstudio	ccStudio	
com.canon.eos-lens-registration-tool,com.canon.eos-utility,com.canon.eos-utility-3,com.canon.updatechecker,jp.co.canon.ic.camerasurveyprogram	Canon EOS Utility	Library/Preferences/com.canon.EOS Utility 2.plist
com.canonical.multipassgui	Multipass	Library/Application Support/multipass|Library/Application Support/multipass-gui|Library/Preferences/multipass
com.carallon.sacnview	sACNView	
com.carsten-mielke.redquits	RedQuits	
com.catforce.timemator.group,com.catforce.timemator.macos.timematorwidgets,group.catforce.timemator	Timemator	Library/Application Support/Timemator
com.cc.candy-crisis	Candy Crisis	Library/Application Support/CandyCrisis
com.chamburr.glance,com.chamburr.glance.qlplugin	Glance	
com.change-vision.astah.professional	Change Vision Astah Professional	.astah|.astah/professional
com.change-vision.astah.uml	Change Vision Astah UML	
com.charcoaldesign.swiftformat-for-xcode.sourceeditorextension	SwiftFormat for Xcode	
com.charliemonroe.downie,d43xn356jm.downie	Downie 4|Downie	
com.charliemonroe.permute.metadataprocessor	Permute 4|Permute	
com.chigusa-web.clibor	Clibor|Clibor for Mac	
com.choosyosx.choosy,com.choosyosx.choosy.safari,com.choosyosx.choosy.share,com.choosyosx.choosyprefpane	Choosy	Library/Application Support/BraveSoftware/Brave-Browser-Beta/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/BraveSoftware/Brave-Browser-Nightly/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/BraveSoftware/Brave-Browser/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Choosy|Library/Application Support/com.operasoftware.Opera/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/com.operasoftware.OperaDeveloper/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/com.operasoftware.OperaNext/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Google/Chrome Beta/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Google/Chrome Canary/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Google/Chrome Dev/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Google/Chrome/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Microsoft Edge Beta/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Microsoft Edge Canary/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Microsoft Edge Dev/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Microsoft Edge/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Mozilla/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Vivaldi Snapshot/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json|Library/Application Support/Vivaldi/NativeMessagingHosts/com.choosyosx.choosy.nativemessaging.json
com.chrisbongers.gitfit	GitFit	
com.cindori.backdrop.wallpaper,com.cindori.backdrop.wallpaperextension,com.cindori.backdropmetal	Backdrop	Library/Application Support/Backdrop|Library/Application Support/BackdropWallpaper
com.cisco.jabber	Cisco Jabber	Library/Application Support/Cisco/Unified Communications/Jabber|Library/Logs/Jabber
com.cisco.webex.cisco-webex-start,com.cisco.webex.webexmta,com.cisco.webexmeetingsapp,com.cisco.webexmta	Webex Meetings	Library/Application Support/WebEx Folder|Library/Application Support/WebEx Folder/Add-ons/Cisco WebEx Start.app|Library/Application Support/WebEx Folder/atgpcext64.bundle|Library/Application Support/WebEx Folder/T33_64UMC*|Library/Internet Plug-Ins/WebEx64.plugin
com.citrixfiles.ens.service,com.sharefile.desktop.widget,com.sharefile.desktop.widget.citrixfileprovider,group.sharefile.desktop	ShareFile	.sharefile.swp|Library/Application Support/ShareFileRecovery|Library/Logs/com.sharefile.desktop.widget
com.cloudflare.1dot1dot1dot1.macos,com.cloudflare.1dot1dot1dot1.macos.loginlauncherapp	Cloudflare WARP	Library/Caches/com.plausiblelabs.crashreporter.data/com.cloudflare.1dot1dot1dot1.macos
com.cloudup.cloudup.shareextension	Cloudup	Library/Application Support/Cloudup
com.cmuxterm.app.share	cmux	.cmux|.cmuxterm|.config/cmux|Library/Application Support/cmux|Library/Caches/cmux|Library/Caches/cmux-home|Library/Caches/SentryCrash/cmux|Library/Logs/cmux-focus.log|Library/Logs/cmux-update.log|Library/Logs/com.cmuxterm.app
com.codeexpander	CodeExpander	Library/Caches/codeexpander|Library/Logs/com.codeexpander.pro
com.coderforart.mweb	MWeb Pro	Library/Application Support/MWeb
com.codetay.inputmethod.xkey	XKey	Library/Application Support/XKey
com.codeux.irc.textual	Textual	Library/Application Support/Textual
com.codeweavers.crossover	CrossOver	Library/Application Support/CrossOver|Library/Caches/Cleanup At Startup/CrossOver CD Helper.app|Library/Caches/CrossOver|Library/Logs/CrossOver
com.codicesoftware.plasticscm,com.codicesoftware.unityvcstray	Unity Version Control	
com.cogsciapps.hook.sharingextension	Hookmark|Hook	Library/Logs/com.cogsciapps.hook
com.colliderli.iina.openiniina	IINA	Library/Logs/com.colliderli.iina
com.company.mega,com.company.mega12	MEGA	
com.company.syncovery,syncovery.ini	Syncovery	Library/Application Support/Syncovery|Library/Logs/Syncovery|Library/Preferences/Syncovery
com.concept2.lcu,com.concept2.utility	Concept2 Utility	Library/Application Support/Concept2
com.copilot.production,group.com.copilot.production	Copilot	
com.coppertino.voxagent	VOX	
com.corecode.macupdaterlaunchhelper	MacUpdater	Library/Application Support/MacUpdater*|Library/Logs/Mac Updater Logs
com.corecode.ssdreporter,com.corecode.ssdreporterlaunchhelper	SSDReporter|SSDReporter Free	
com.coronalabs.corona_simulator,com.coronalabs.coronaconsole	Solar2D	Library/Application Support/Corona|Library/Application Support/Corona Simulator
com.corsair.controlcenterlauncher,com.elgato.controlcenter-mac	ControlCenter|Elgato Control Center	Library/Application Support/Elgato Control Center|Library/Caches/com.plausiblelabs.crashreporter.data/com.corsair.ControlCenter
com.crashlytics.data,io.fabric.sdk.mac.data	duet|Duet	Library/Caches/com.crashlytics.data/com.kairos.duet*|Library/Caches/io.fabric.sdk.mac.data/com.kairos.duet*|Library/Caches/SentryCrash/duet
com.crashplan.app,com.crashplan.desktop	CrashPlan	Library/Application Support/CrashPlan|Library/Logs/CrashPlan
com.creaceed,com.creaceed.prizmo	Prizmo	
com.creative.creativecache.realm,com.creative.ios.creativeapp.logs	Creative	
com.crestron.airmedia2	Crestron AirMedia	Library/Application Support/Crestron|Library/Application Support/Crestron/AirMedia
com.crisp.app.sparkle	Crisp	Library/Application Support/Crisp
com.crystalmaker.bundle.v11,group.com.crystalmaker.bundle.v11,group.com.crystalmaker.crystalmaker.v11	CrystalMaker	
com.crystalmaker.crystaldiffract.v7.quicklookplugin,com.crystalmaker.crystaldiffract.v7.thumbnailextension	CrystalDiffract	
com.crystalmaker.crystalviewer.v11	CrystalViewer	
com.cyberpower.powerpanel-personal.client	CyberPower PowerPanel Personal	Library/Preferences/PowerPanel Personal.plist
com.datadoghq.agent	Datadog Agent	.datadog-agent
com.dbklabs.clicker-for-youtube.open-in-clicker-for-youtube	Clicker for YouTube	
com.dbschema.dbschema	DbSchema	
com.decisivetactics.serial.direct	Serial	
com.decosoftware.deco	Deco	.Deco
com.deezer.deezer	Deezer	Library/Application Support/Caches/deezer-desktop-updater|Library/Application Support/Deezer|Library/Application Support/deezer-desktop|Library/Logs/Deezer|Library/Logs/deezer-desktop
com.devon-technologies	DEVONthink	Library/Application Support/DEVONthink*|Library/Metadata/com.devon-technologies.think*|Library/Scripts/Applications/DEVONagent|Library/Scripts/Folder Action Scripts/DEVONthink*
com.devon-technologies.get	DEVONagent|DEVONagent Pro	Library/Application Support/DEVONagent|Library/Caches/DEVONagent|Library/Caches/TemporaryItems/DEVONagent
com.devstorm.dc3	DCommander	
com.devtoys.app,com.devtoys.preview	DevToys	
com.devuap.beautyshotapp.xnapper-mac-share-extension	Xnapper	Library/Application Support/Xnapper|Library/Caches/Xnapper
com.digidna.imazing3.7.2.25748mac.mini,com.digidna.imazing3mac.mini	iMazing	Library/Application Support/iMazing|Library/Application Support/iMazing Mini|Library/Application Support/MobileSync/Backup/iMazing.Versions|Library/Caches/com.plausiblelabs.crashreporter.data/com.DigiDNA.iMazing3Mac.Mini|Library/Caches/iMazing
com.digiexam.student	Digiexam|digiexam	Library/Application Support/Digiexam|Library/Logs/com.digiexam.student
com.digitalrebellion.preferencemanager,com.digitalrebellion.softwareupdate	Preference Manager	Library/Logs/Digital Rebellion
com.digitalsuburban.dexed,dexed.settings	Dexed	
com.displaylink.displaylinkshared,com.displaylink.displaylinkuseragent,com.displaylink.displaylinkxpcservice	DisplayLink USB Graphics Software	
com.dmitrynikolaev.numi.numiextension	Numi	Library/Application Support/Numi|Library/Caches/com.crashlytics.data/com.dmitrynikolaev.numi|Library/Caches/io.fabric.sdk.mac.data/com.dmitrynikolaev.numi|Library/Caches/Numi
com.docker.docker,group.com.docker	Docker|Docker Desktop	.docker|.docker/bin|Library/Application Support/com.bugsnag.Bugsnag/com.docker.docker|Library/Application Support/Docker Desktop|Library/Application Support/docker-secrets-engine|Library/Caches/com.plausiblelabs.crashreporter.data/com.docker.docker|Library/Caches/Docker Desktop|Library/Caches/docker-secrets-engine|Library/Caches/KSCrashReports|Library/Caches/KSCrashReports/Docker|Library/Logs/Docker Desktop
com.donutbrowser.donut-browser	Donut|Donut Browser	Library/Application Support/DonutBrowser|Library/Caches/DonutBrowser|Library/Logs/com.donutbrowser
com.doomlaser.cursorcerer	Cursorcerer	
com.dortania.opencore-legacy-patcher,com.dortania.opencore-legacy-patcher-wxpython	OpenCore Legacy Patcher	Library/Logs/Dortania
com.downloader.mipony	Mipony	.config/Mipony
com.drakeet.purewriter	Pure Writer Desktop	
com.drbuho.buholaunchpad.launcher	BuhoLaunchpad	Library/Application Support/BuhoLaunchpad|Library/Application Support/BuhoLaunchpadServer|Library/Caches/SentryCrash/BuhoLaunchpadServer|Library/Logs/BuhoLaunchpadServer
com.dreamtonics.downloader.voicepeak,com.dreamtonics.voicepeak.editor	VOICEPEAK	Library/Caches/voicepeak|Library/Caches/voicepeak-downloader
com.dropbox.activityprovider,com.dropbox.alternatenotificationservice,com.dropbox.client.crashpad,com.dropbox.dropboxupdater,com.dropbox.foldertagger,com.getdropbox.dropbox.fileprovider,com.getdropbox.dropbox.garcon,com.getdropbox.dropbox.transferextension,com.getdropbox.dropboxmetainstaller	Dropbox	.dropbox|Library/Application Support/Dropbox|Library/Application Support/DropboxElectron|Library/Application Support/FileProvider/com.getdropbox.dropbox.fileprovider|Library/Caches/com.plausiblelabs.crashreporter.data/com.dropbox.DropboxMacUpdate|Library/CloudStorage/Dropbox|Library/Dropbox|Library/Dropbox/DropboxMacUpdate.app/Contents/MacOS/DropboxMacUpdate|Library/Logs/Dropbox_debug.log
com.droplr.droplr-mac	Droplr	
com.druva.insync,com.druva.insync.finderplugin,com.druva.insyncclient	Druva inSync	Library/Application Support/inSync|Library/Application Support/inSyncClient
com.dswiss.securesafe,com.dswiss.securesafe.sync	SecureSafe	Library/Caches/DSwiss/securesafe
com.duosecurity.devicehealth.localdata,com.duosecurity.duo-device-health	Duo Desktop	Library/Logs/Duo Desktop
com.dwarvesv.launcherapplication	Hidden Bar	
com.dymo.dymo-webapi-mac-host	Dymo Connect	
com.ea.ea-app-migrator,com.ea.eacefsubprocessrenderer,com.ea.mac.eaapp	EA App	Library/Application Support/Electronic Arts|Library/Caches/EA app|Library/Caches/EALaunchHelper
com.ealeksandrov.provisionql,com.ealeksandrov.provisionql.preview,com.ealeksandrov.provisionql.thumbnail	ProvisionQL	
com.earnapp,com.earnapp.brdsdk.shared,com.earnapp.launcher,com.earnapp.perr,com.earnapp.perr_once	EarnApp	Library/Application Support/EarnApp_Data
com.econtechnologies.backgrounder.camonitorbackgrounder,com.econtechnologies.chronoagent.prefpane	ChronoAgent	
com.econtechnologies.backgrounder.chronosync,com.econtechnologies.chronosync	ChronoSync	Library/Logs/ChronoSync
com.egnyte.desktopapp.fileprovider,com.egnyte.desktopapp.finderhelper,com.egnyte.desktopapp.finderhelper.findersync,group.com.egnyte.desktopapp	Egnyte	Library/Application Support/FileProvider/com.egnyte.DesktopApp.FileProvider|Library/Caches/SentryCrash/EgnyteLaunchHelper|Library/Caches/SentryCrash/EgnyteUpgradeChecker|Library/CloudStorage/Egnyte-*
com.electron.aqua-voice	Aqua Voice	Library/Application Support/Aqua Voice|Library/Logs/Aqua Voice
com.electron.daedalus-mainnet	Daedalus Mainnet	Library/Application Support/Daedalus Mainnet
com.electron.dialpad	Dialpad	Library/Application Support/Dialpad
com.electron.gitify.helper	Gitify	Library/Application Support/gitify|Library/Caches/gitify-updater|Library/Logs/gitify
com.electron.hackolade	Hackolade	Library/Application Support/Hackolade
com.electron.lark	LarkSuite|Lark	
com.electron.lark.font_workaround	Lark|Feishu	
com.electron.pritunl	Pritunl	Library/Application Support/pritunl|Library/Caches/pritunl
com.electron.razer-macos.helper.renderer	Razer macOS	
com.electron.wispr-flow.accessibility-mac-app	Wispr Flow	Library/Application Support/Wispr Flow|Library/Caches/SentryCrash/Wispr Flow|Library/Logs/Wispr Flow
com.elgato.camerahub	Elgato Camera Hub	Library/Logs/CameraHub
com.elgato.streamdeck	Elgato Stream Deck	Library/Caches/com.plausiblelabs.crashreporter.data/com.elgato.StreamDeck
com.elijahpotter.harper-desktop	Harper|Harper Desktop	Library/Application Support/harper-desktop
com.eltima.activator.xml,com.eltima.cloudmounter.cmfindersync,com.eltima.cloudmounter.mountprovider	CloudMounter|Eltima CloudMounter	Library/Application Support/FileProvider/com.eltima.cloudmounter.mountprovider|Library/Logs/CloudMounter.log
com.eltima.folx3.folxsafariextension	Folx	Library/Application Support/Eltima Software/Folx3|Library/Application Support/Folx|Library/Application Support/Google/Chrome/NativeMessagingHosts/com.eltima.folx.host.json|Library/Application Support/Mozilla/NativeMessagingHosts/com.eltima.folx.host.json|Library/Internet Plug-Ins/Folx3Plugin.plugin|Library/Logs/Folx.log|Library/Logs/Folx3.log
com.eltima.syncmate.com.eltima.syncmateservice	SyncMate	Library/Application Support/SyncMate*|Library/Logs/SyncMate.log
com.emclient.mail.client,com.emclient.mail.client.share	eM Client	
com.emdash.stable	Emdash	Library/Application Support/Emdash|Library/Logs/emdash
com.emeet.studio.next,com.emeet.studio.next.mac-camera-extension	EMEET STUDIO	Library/Application Support/EMEET STUDIO|Library/Caches/EMEET STUDIO|Library/Logs/EMEET STUDIO
com.enttec.emu	ENTTEC Emu	
com.enviouswispr.app.share,com.enviouswispr.mac-share	EnviousWispr	Library/Application Support/EnviousWispr|Library/Caches/EnviousWispr|Library/Logs/EnviousWispr
com.epilande.annotate	Annotate	
com.epistates.mcpsafari.extension	MCPSafari	.config/mcp-safari|Library/Application Support/MCPSafari
com.epson.printlayout	Epson Print Layout	
com.eusoft.dehelper.lightpeek,com.eusoft.dehelper.quicklook	Dehelper	Library/Eudb_de
com.eusoft.eudic.lightpeek,com.eusoft.eudic.quicklook	Eudic	Library/Eudb_en
com.eusoft.frhelper.lightpeek,com.eusoft.frhelper.quicklook	Frhelper	Library/Eudb_fr
com.evernote.edam.usage,com.yinxiang.mac.sharingextension	印象笔记|Evernote	
com.expandrive,com.expandrive.expandrive.fileprovider	ExpanDrive	Library/Application Support/ExpanDrive|Library/Logs/ExpanDrive
com.express.vpn	ExpressVPN	
com.fannywidget.today-extension,com.fannywidget.widget	Fanny	Library/Logs/Fanny
com.fatcatsoftware.powerphotoslibrarylist	PowerPhotos	Library/Caches/com.plausiblelabs.crashreporter.data/com.fatcatsoftware.PowerPhotos|Library/Logs/PowerPhotos
com.fbreader	FBReader	.FBReader
com.fender.ucapp,com.presonus.ucapp	Universal Control	Library/Application Support/Fender/Universal Control|Library/Application Support/PreSonus/universalcontrol|Library/Caches/Juce/Universal Control|Library/Preferences/Fender/Universal Control
com.fidelity.activetrader	Fidelity Trader+	
com.filefaker.native.filefaker	FileFaker	
com.finetuneapp.finetune	FineTune	
com.finkit.manictime.tracker	ManicTime	.local/share/manictime|Library/Application Support/ManicTime
com.fiplab.copyclip	CopyClip 2|CopyClip	
com.fleetdm.fleet-desktop,com.fleetdm.fleet-desktop.pssoextension	Fleet Desktop	
com.flexibits.cardhop.mac.bluetoothdialer,com.flexibits.cardhop.mac.launcher	Cardhop	
com.flexibits.fantastical2.mac.helper,com.flexibits.fbcaldav	Fantastical	
com.fluidapp.fluid2	Fluid	Library/Application Support/Fluid
com.fluxdown.app.agent,dev.zerx.fluxdown	FluxDown	Library/Application Support/fluxdown
com.flyingmeat.acorn8.acornappex	Acorn	Library/Application Support/Acorn
com.focusrite.focusritecontrol,com.juce.locks	Focusrite Control	Library/Application Support/Focusrite|Library/Logs/Focusrite Control
com.forestudio.vitals.controls	Vitals	Library/Application Support/Vitals
com.freron.mailmate.mailmateshare	MailMate	Library/Application Support/MailMate
com.frontapp.front.shareextension	Front	Library/Application Support/Front|Library/Caches/Front|Library/FrontBoard|Library/Logs/Front
com.ftdi.vcp.dext	FTDIUSBSerialDextInstaller_1_5_0|FTDIUSBSerialDextInstaller|FTDI VCP Driver	
com.fujifilm.denji.pixel-shift-combiner	Fujifilm Pixel Shift Combiner	
com.fujifilm.fujifilm-tether-app	FUJIFILM TETHER APP	Library/Application Support/com.fujifilm.denji/FUJIFILM TetherApp
com.fujitsu.pfu,com.fujitsu.pfu.scansnaphome,com.fujitsu.pfu.ssmenubar,jp.co.pfu.sshomewizard	ScanSnap Home	Library/Application Support/PFU
com.fusetools.fuse.tray,com.fusetools.fusestudio	Fuse Studio	
com.fxfactory.fxfactory,com.fxfactory.fxfactoryservice.pluginkit	FxFactory	Library/Application Support/FxFactory
com.gamemac.www.quicklook,com.gamemac.www.thumbnail	GameHub	Library/Application Support/GameHub|Library/Logs/com.gamemac.www
com.gaosun.eul.batterywidget,com.gaosun.eul.cpuwidget,com.gaosun.eul.memorywidget,com.gaosun.eul.networkwidget,com.gaosun.eul.shared	eul	
com.garmin.basecamp,com.garmin.mapinstall,com.garmin.mapmanager	Garmin BaseCamp	Library/Application Support/Garmin|Library/Caches/Garmin|Library/Logs/Garmin
com.garmin.renu,com.garmin.renu.client,com.garmin.renu.service,com.garmin.renu.service.crashreporter	Garmin Express	Library/Application Support/Garmin/Express
com.getcoldturkey.blocker,com.getcoldturkey.blocker-shared-data	Cold Turkey	
com.github.copilotforxcode.editorextension,group.com.github.copilotforxcode	GitHub Copilot for Xcode	Library/Logs/GitHubCopilot
com.github.fuji-mak.capsomnia	Capsomnia	Library/Caches/Capsomnia|Library/Logs/Capsomnia
com.github.ivoronin.tomatobar	TomatoBar	
com.github.macadmins.nudge	Nudge	
com.github.macadmins.supportcompanion	Support Companion	Library/Application Support/SupportCompanion
com.github.osxfuse.osxfuseprefpane	OSXFUSE	
com.glip.glip.helper	Glip|RingCentral Classic	Library/Application Support/Glip
com.globaldelight.capto.web	Capto	
com.glouel.aerial-app.aerialscreensaverextension,com.glouel.aerial-app.screensaverextension	Aerial	Library/Application Support/Aerial|Library/Logs/Aerial|Library/Screen Savers/Aerial.saver
com.godspeedapp.godspeed	Godspeed	Library/Application Support/Godspeed
com.gog.galaxy,com.gog.galaxy.cef.renderer,gog.com	GOG Galaxy	
com.goodsnooze.macwhisper.shareextension,group.com.goodsnooze.macwhisper.share	MacWhisper	Library/Application Support/MacWhisper
com.google.analyticsoptoutsafari.extension	Google Analytics Opt Out	
com.google.chrome.beta	Google Chrome Beta	Library/Application Support/Google|Library/Application Support/Google/Chrome Beta|Library/Caches/Google|Library/Caches/Google/Chrome Beta|Library/Google|Library/Google/Google Chrome Brand.plist|Library/Google/GoogleSoftwareUpdate|Library/Logs/GoogleSoftwareUpdateAgent.log
com.google.chrome.canary	Google Chrome Canary	Library/Application Support/Google|Library/Application Support/Google/Chrome Canary|Library/Caches/Google|Library/Caches/Google/Chrome Canary|Library/Google|Library/Google/Google Chrome Brand.plist|Library/Google/GoogleSoftwareUpdate|Library/Logs/GoogleSoftwareUpdateAgent.log
com.google.chrome.dev	Google Chrome Dev	Library/Application Support/Google|Library/Application Support/Google/Chrome Dev|Library/Caches/Google|Library/Caches/Google/Chrome Dev|Library/Google|Library/Google/Google Chrome Brand.plist|Library/Google/GoogleSoftwareUpdate|Library/Logs/GoogleSoftwareUpdateAgent.log
com.google.chromeremotedesktop.me2me-host-uninstaller	Chrome Remote Desktop	
com.google.drivefs,com.google.drivefs.finderhelper.findersync,group.com.google.drivefs	Google Drive	Library/Application Support/FileProvider/com.google.drivefs.fpext|Library/Application Support/Google/DriveFS|Library/Preferences/Google Drive File Stream Helper.plist
com.google.geminimacos.findersync,com.google.geminimacos.launcher,com.google.geminimacos.widgetextension,group.com.google.gemini	Gemini	Library/Google/GoogleSoftwareUpdate/Actives/com.google.GeminiMacOS
com.google.googleearthpro	Google Earth Pro	Library/Application Support/Google Earth|Library/Caches/Google Earth
com.google.inputmethod.japanese.tool.configdialog,com.google.uninstallgooglejapaneseinput	Google Japanese Input Method Editor	Library/Application Support/Google/JapaneseInput|Library/Logs/GoogleJapaneseInput
com.google.keystone,com.google.softwareupdate	Google Chrome	Library/Application Support/Google|Library/Application Support/Google/Chrome|Library/Caches/Google|Library/Caches/Google/Chrome|Library/Google|Library/Google/Google Chrome Brand.plist|Library/Google/GoogleSoftwareUpdate|Library/Logs/GoogleSoftwareUpdateAgent.log
com.google.security.zynamics.bindiff	BinDiff	
com.googlecode.iterm2.itermcompanion	iTermCompanion|iTerm2 Companion Plugin	
com.googlecode.iterm2.itermfileprovider,com.googlecode.iterm2.private	iTerm|iTerm2	Library/Application Support/iTerm|Library/Application Support/iTerm2
com.googlecode.rimeime.inputmethod.squirrel,im.rime.inputmethod.squirrel	Squirrel	
com.gorillized,com.gorillized.outlinemac.standalone.extension,com.gorillized.outlinemac.standalone.widget	Outline	Library/Application Support/Outline|Library/Outline
com.governikus.ausweisapp2	AusweisApp	
com.graphpad.prism.autocomplete	Prism 11|GraphPad Prism	Library/Application Support/GraphPad|Library/Logs/GraphPad
com.guillemot.djuced	DJUCED	Library/Caches/com.plausiblelabs.crashreporter.data/com.Guillemot.DJUCED
com.gyazo.gif,com.gyazo.mac,com.gyazo.menu	Nota Gyazo GIF	
com.hacksore.overlayed	Overlayed	
com.hancom.office.hwp12.mac.general,com.hancom.office.hwp12.mac.general.hwpqlext	Hancom Docs	
com.hankuper.adlock.desktop	AdLock	
com.happeningstudios.coverload	CoverLoad	
com.haystacksoftware.arq,com.haystacksoftware.arqmonitor	Arq	Library/Application Support/Arq *|Library/Arq|Library/Arq *
com.haystacksoftware.arqcloudbackup	Arq Cloud Backup	Library/Application Support/ArqCloudBackup|Library/Logs/Arq Cloud Backup
com.hegenberg.bettertouchtool.bettertouchtool-widgets,com.hegenberg.bettertouchtool.bttfindercontextmenu	BetterTouchTool	Library/Application Support/BetterTouchTool
com.hguandl.meoasstmac	MAA	
com.hiarcs.chessexplorer	(Deep) HIARCS Chess Explorer	Library/Preferences/com.hiarcs.Chess Explorer.plist
com.hitnmix.hitnmix	RipX	
com.hmarr.vitals-launchatloginhelper	Vitals	
com.hnc.discord.helper.plugin,com.hnc.discord.helper.renderer	Discord	Library/Application Support/discord
com.hogbaysoftware.taskpaper3.direct	TaskPaper	Library/Application Support/TaskPaper
com.houdah.houdahspot4.finderextension,com.houdah.houdahspot4.houdahspotquickaction	HoudahSpot	Library/Mail/Bundles/HoudahSpotMailPlugin.mailbundle
com.hp.aio.faxarchive,com.hp.customer.uploader,com.hp.devicemodel.hpdot4d,com.hp.dm.hpdot4d,com.hp.event.status.handler.generic,com.hp.hp-scanner,com.hp.hp_laserjet_professional_utility,com.hp.hpaioscan,com.hp.hpaiotulip,com.hp.hpdot4scan,com.hp.hpm1210_1130.hp_laserjet_professional_utility,com.hp.hpsoapscan,com.hp.ledmscan,com.hp.printerutility,com.hp.scanmodule,com.hp.scanmodule3,com.hp.scanservice	HP Printer Drivers	Library/Application Support/HP|Library/Application Support/HP/Product Improvement Study|Library/Logs/hp|Library/Logs/hp/HP Product Research.log
com.hszb.hstongmac,com.hszq.hssecuritiesformac	HSTong|VBrokers	
com.ichemlabs.chemdoodle	ChemDoodle	
com.iconfactory.xscope.cache	xScope	
com.icons8.lunacy,icons8.lunacy	Lunacy	.local/share/Icons8/Lunacy
com.icons8.pichon	Pichon	Library/Application Support/Pichon
com.id-design.v8.whatsize	WhatSize	Library/Application Support/WhatSize|Library/Logs/WhatSize
com.igorstumberger.dockey	dockey	
com.ikmultimedia.productmanager	IK Product Manager	Library/Preferences/com.ikmultimedia.Product Manager.plist|Library/Preferences/com.ikmultimedia.Product Manager.plist.lockfile
com.image-line.flstudio	FL Studio	
com.imimot.mitti.3	Mitti	Library/Application Support/Mitti|Library/Logs/Mitti
com.indievelo.client,com.indievelo.launcher	TPVirtual-Launcher|TrainingPeaks Virtual	
com.infinitekind.moneydanceosx	Moneydance	
com.infomaniak.drive.desktopclient,com.infomaniak.drive.desktopclient.extension,com.infomaniak.drive.desktopclient.gui,com.infomaniak.drive.desktopclient.loginitemagent	kDrive	Library/Application Support/kDrive|Library/Logs/kDrive|Library/Preferences/kDrive
com.inmusicbrands.softwareunlock	inMusic Software Center	Library/Application Support/inMusic Software Center
com.input0,com.input0.app	Input0|Input 0	Library/Logs/com.input0
com.insta360.linkcontroller	Insta360 Link Controller	Library/Application Support/Insta360/Insta360 Link Controller|Library/Caches/com.plausiblelabs.crashreporter.data/com.insta360.linkcontroller|Library/Caches/Insta360/Insta360 Link Controller
com.insta360.studio	Insta360 Studio	Library/Application Support/Insta360/Insta360 Studio|Library/Caches/com.plausiblelabs.crashreporter.data/com.insta360.studio|Library/Caches/Insta360/Insta360 Studio
com.insta360.wavecontroller	Insta360 Wave Controller	Library/Application Support/Insta360|Library/Application Support/Insta360 Wave Controller|Library/Application Support/Insta360/Insta360 Wave Controller|Library/Caches/Insta360 Wave Controller
com.install4j.4549-9647-2313-4375.uninstaller,roomeqwizard.launcher	REW	Library/Logs/REW
com.install4j.5517-2803-0637-4585.7979	SmartBear SoapUI	.soapuios|Library/Application Support/SoapUI-*
com.install4j.5557-0173-2810-0000,com.install4j.5557-0173-2810-0000.22,com.install4j.5557-0173-2810-0000.6858,com.install4j.5557-0173-2810-0000.uninstaller	IBKR Desktop	Library/Application Support/IBKR Desktop
com.install4j.5889-6375-8446-2021	Trader Workstation	Library/Application Support/Trader Workstation
com.install4j.7853-9376-5862-1224.24,com.install4j.installations	AsciidocFX	.AsciidocFX-1.8.10
com.install4j.np-fr-2025.557,com.install4j.np-fr-2025.81	FriTax 2025	
com.insynchq.insync.insync-finder-integration	Insync	Library/Application Support/Insync
com.interceptsuite.proxybridge,com.interceptsuite.proxybridge.extension	ProxyBridge	
com.interviewman.launcher	InterviewMan Launcher|InterviewMan	Library/Application Support/CoreSpeech Helper|Library/Caches/com.crashlytics.data/com.interviewman.*
com.intii.copilotforxcode,com.intii.copilotforxcode.editorextension	Copilot for Xcode	
com.intuitibits.airtool2	Airtool	Library/Application Support/Airtool 2
com.intuitibits.wifiexplorerpro3	WiFi Explorer Pro	Library/Application Support/WiFi Explorer Pro 3
com.ipvanish.ipvanish.secure-browser.action-extension	IPVanish VPN|IPVanish	Library/Logs/IPVanish VPN
com.iriun.macwebcam,com.iriun.webcam	Iriun	
com.ironcladapp.rivet	Rivet	
com.isaacmarovitz.whisky.whiskythumbnail	Whisky	Library/Logs/com.isaacmarovitz.Whisky
com.itsytv.app	Itsytv	
com.ivacy.mac	Ivacy	
com.ivg-design.sidebarfavorites	SidebarFavorites Manager	Library/Application Support/SidebarFavorites
com.iwascoding.garagesale	GarageSale	
com.izotope.audioplugins.productportal	Izotope product portal	Library/Application Support/iZotope
com.jabra.avaya3driver,com.jabra.avayadriver,com.jabra.briadriver,com.jabra.directonline,com.jabra.prefsettings,com.jabra.softphoneservice,nl.superalloy.oss.terminal-notifier	Jabra Direct	Library/Application Support/Jabra|Library/Application Support/Jabra Direct|Library/Application Support/JabraSDK|Library/Logs/Jabra Direct
com.jagex.launcher	Jagex	Library/Application Support/Jagex Launcher
com.jakefishman.touchbarvisualizer,com.jakefishman.touchbarvisualizer-launchatloginhelper	AVTouchBar	
com.javis.tokenmonitor.widget,group.com.javis.tokenmonitor.macos	Token Monitor	Library/Application Support/Token Monitor|Library/Logs/Token Monitor
com.jeremyvizzini.metaimage-paddle,com.jeremyvizzini.metaimage.macos	MetaImage	Library/Application Support/MetaImage
com.jeremyvizzini.metarename-paddle	MetaRename	Library/Application Support/MetaRename
com.jeremyvizzini.metavideo-paddle,com.jeremyvizzini.metavideo.macos	MetaVideo	Library/Application Support/MetaVideo
com.jetbrains.aqua-eap.savedstate	Aqua	Library/Application Support/JetBrains/Aqua2024.3|Library/Caches/JetBrains/Aqua2024.3|Library/Logs/JetBrains/Aqua2024.3
com.jetbrains.goland.savedstate	GoLand|Goland	Library/Application Support/JetBrains/GoLand|Library/Application Support/JetBrains/GoLand2026.3|Library/Caches/JetBrains/GoLand2026.3|Library/Logs/JetBrains/GoLand2026.3
com.jetbrains.toolbox.renderer	JetBrains Toolbox	Library/Application Support/JetBrains|Library/Application Support/JetBrains/Toolbox|Library/Caches/JetBrains|Library/Caches/JetBrains/Toolbox|Library/Logs/JetBrains|Library/Logs/JetBrains/Toolbox
com.jetbrains.writerside-eap.savedstate	Writerside 2024.3 EAP|Writerside	Library/Application Support/JetBrains/Writerside2024.3|Library/Caches/JetBrains/Writerside2024.3|Library/Logs/JetBrains/Writerside2024.3
com.jgraph.drawio.desktop.previewextension,draw.io,draw.io-updater	draw.io|draw.io Desktop	Library/Logs/draw.io
com.jinghaoshe.ezip	MacZip	
com.jintin.swimat.extension	Swimat	
com.jitouch.jitouch	Jitouch	Library/Logs/com.jitouch.Jitouch.log|Library/Logs/com.jitouch.Jitouch.prefpane.log
com.jupe.macpulse.macpulsewidgets,com.jupe.macpulse.systemcache	MacPulse	Library/Application Support/MacPulse
com.justgetflux.flux	Flux|f.lux	Library/Application Support/Flux
com.justsystems.onlineupdate,com.justsystems.updatechecker	ATOK	
com.kagi.kagimacos.iconservice,com.kagi.kagimacos.shareextension	Orion|Orion Browser	Library/Application Support/Orion
com.kenichimaehashi.lyricsmaster	Lyrics Master	
com.kevinhermawa.ollamac,com.kevinhermawan.ollamac	Ollamac	
com.kiding.inputmethod.sok	SokIM	
com.kingsoft.wpsoffice.mac,com.kingsoft.wpsoffice.mac.findersync,com.kingsoft.wpsoffice.mac.recentfiles,com.kingsoft.wpsoffice.mac.wpsfindermenu,yk4wke5wam.wpsoffice	wpsoffice|WPS Office	
com.kinoni.epoccam	EpocCam	
com.kitlangton.hex	Hex	.config/hex|Library/Application Support/hex
com.knockoutsoft.ndm	Ninja Download Manager	Library/ndm
com.knollsoft.hightoplauncher	HighTop	Library/Application Support/HighTop*
com.knollsoft.hyperkeylauncher	Hyperkey	Library/Application Support/Hyperkey
com.knollsoft.middlelauncher	Middle	Library/Application Support/Middle
com.knollsoft.rectanglelauncher	Rectangle	Library/Application Support/Rectangle
com.krill.coderunner.coderunnerthumbs	CodeRunner	Library/Application Support/CodeRunner|Library/Autosave Information/com.krill.CodeRunner.plist
com.kubernetic.desktop.helper	Kubernetic	.kubernetic|Library/Application Support/Kubernetic|Library/Logs/Kubernetic
com.kubetail.desktop	Kubetail	Library/Application Support/Kubetail|Library/Caches/Kubetail|Library/Logs/Kubetail
com.kyome.neo.runcat	RunCatNeo|RunCat Neo	
com.lab421.forel.licensing	Forel	
com.lamquangminh.evkey,com.lamquangminh.evkeyhelper	EVKeyMac|EVKey	
com.lapcatsoftware.bonjeff	Bonjeff	
com.lastpass.lastpass,com.lastpass.lastpassmacdesktop.safariext	LastPass	
com.ledger.live.helper	Ledger Wallet	Library/Application Support/Ledger Wallet
com.lemkesoft.graphicconverter	GraphicConverter 12|GraphicConverter	Library/Application Support/GraphicConverter
com.lemon.lvpro.helper.renderer	VideoFusion-macOS|VideoFusion	
com.lgsi.onscreen-control,com.lgsi.oscmultimonitor	LG OnScreen Control	
com.lighting.huesync,com.lighting.huesync.watchdog	Philips Hue Sync	Library/Caches/Hue Sync|Library/Preferences/com.lighting.huesync.Hue Sync.plist
com.lightpillar.mosaic	Mosaic	
com.linebreak.cloudappmacosx-launchatloginhelper,com.linebreak.cloudappmacosx.share	Zight	Library/Logs/Zight
com.linguee.deeplcopytranslator.deepltranslatorfinderext,group.com.linguee.deepl	DeepL	Library/Application Support/DeepL
com.lirik.zush.findermenu	Zush	Library/Application Support/Zush|Library/Caches/Zush
com.literatureandlatte.scrivener	Scrivener	Library/Application Support/Scrivener
com.localsr.desktop.next	LocalSR	Library/Application Support/LocalSR|Library/Caches/LocalSR|Library/Caches/localsr-next|Library/Caches/localsr-worker|Library/Services/Enhance with LocalSR Next Preview.workflow|Library/Services/Enhance with LocalSR.workflow
com.logcg.inputmethod.loginputmac3.settings	LogInputMac3|LoginputMac	Library/Application Support/LogInputMac3
com.logi.cp-dev-mgr,com.logi.lps.settings,com.logi.optionsplus,com.logi.optionsplus.driverhost,com.logi.optionsplus.updater,com.logi.pluginservice,com.logitech.firmwareupdatetool,com.logitech.logiaipromptbuilder	Logitech Options+	Library/Application Support/Logi|Library/Application Support/LogiOptionsPlus|Library/Logs/xlog_logitech
com.logi.ghub,com.logi.ghub.agent,com.logi.ghub.installer,com.logi.ghub.updater	Logitech G HUB	Library/Application Support/lghub
com.logitech.camerasettingsapp2.0,com.logitech.vc.logivccoreservice	Logitech Camera Settings	Library/Application Support/Logitech/com.logitech.vc.camerasettings|Library/Logs/LogiCameraSettings
com.logitech.logi-options,com.logitech.manager.daemon,com.logitech.manager.setting.ffff,com.logitech.manager.uninstaller	Logitech Options	Library/Application Support/Logitech|Library/Application Support/Logitech/Logitech Options|Library/Application Support/Logitech/Options
com.logitech.logitune,com.logitech.logituneinstaller	LogiTune	Library/Application Support/logitune
com.lollipopkit.toolbox.statuswidget	Server Box|ServerBox	Library/Application Support/ServerBox
com.lookingglassfactory.studio	Looking Glass Studio	Library/Application Support/LookingGlassStudio
com.loom.desktop.native	Loom	Library/Application Support/Loom|Library/Logs/Loom
com.loupedeck.loupedeck2,com.loupedeck.loupedeckconfig	Loupdeck	Library/Application Support/Adobe/CameraRaw/Settings/Loupedeck - Karo Holmberg|Library/Application Support/Adobe/CameraRaw/Settings/Loupedeck - Loke Roos|Library/Application Support/Adobe/Lightroom/Export Presets/Loupedeck Exports|Library/Application Support/Adobe/Lightroom/Modules/loupedeck2.lrplugin|Library/Application Support/Capture One/KeyboardShortcuts/Loupedeck_beta.plist|Library/Application Support/LoupedeckConfig|Library/Logs/LoupedeckConfig
com.lowtechguys.clop.finderoptimiser	Clop	.clop-debug-logs|Library/Application Support/Clop|Library/Caches/Clop
com.lukepistrol.timemachinestatus	TimeMachineStatus	
com.lukilabs.lukiapp.craft,group.com.lukilabs.lukiapp.share	Craft	
com.lunii.luniistore	Luniistore	Library/Application Support/Luniitheque
com.lwouis.alt-tab-macos.license,com.lwouis.alt-tab-macos.usage	AltTab	Library/Caches/com.plausiblelabs.crashreporter.data/com.lwouis.alt-tab-macos
com.lynx.4,uk.co.clevertouch.lynx	LYNX Whiteboard by Clevertouch	Library/Application Support/lynx
com.mac-attender.remote_wake_up	Remote Wake Up	Library/Application Support/Remote Wake Up
com.macenhance.macforge.preferenceloader	MacForge	Library/Application Support/MacEnhance
com.macpaw.cleanmymac5.appintentsextension,com.macpaw.cleanmymac5.findersyncextension,com.macpaw.cleanmymac5.healthmonitor,com.macpaw.cleanmymac5.menu	CleanMyMac_5|CleanMyMac	Library/Application Support/CleanMyMac_5|Library/Caches/SentryCrash/CleanMyMac_5|Library/Logs/com.macpaw.CleanMyMac5
com.macpaw.cleanmymac5.cli	CleanMyMac_5_CLI|CleanMyMac CLI	
com.macpaw.clearvpn.macos-site-ver.widget	ClearVPN	
com.macpaw.zh.cleanmymac4.cleanmymacwidget,com.macpaw.zh.cleanmymac4.healthmonitor,com.macpaw.zh.cleanmymac4.menu	CleanMyMac-X|CleanMyMac X Chinese	Library/Application Support/CleanMyMac-X*|Library/Caches/CleanMyMac 4|Library/Logs/CleanMyMac X Menu|Library/Logs/com.macpaw.zh.CleanMyMac4
com.macromates.textmate.preview	TextMate	Library/Application Support/TextMate
com.madda.ghostex.host.editor	Ghostex	.cache/ghostex|.config/ghostex|.ghostex|.local/share/ghostex|.local/state/ghostex|Library/Application Support/Ghostex
com.mailbutler.agent,com.mailbutler.app,group.com.mailbutler.agent	Mailbutler	Library/Caches/SentryCrash/Mailbutler*
com.mailplaneapp.mailplane	Mailplane	Library/Logs/Mailplane
com.mailspring.mailspring	Mailspring	Library/Application Support/Mailspring|Library/Logs/Mailspring
com.maintain.cocktail.goldengate	Cocktail	Library/Logs/Cocktail.log
com.makebybowtie.knuff-osx	Knuff	Library/Caches/com.crashlytics.data/com.madebybowtie.Knuff-OSX
com.makkuk.stillcolor	Stillcolor	
com.malwarebytes.mbam,com.malwarebytes.mbam.frontend,com.malwarebytes.mbam.frontend.agent,com.malwarebytes.mbam.frontend.application	Malwarebytes for Mac	Library/Caches/com.crashlytics.data/com.malwarebytes.mbam.frontend.*|Library/Caches/io.fabric.sdk.mac.data/com.malwarebytes.mbam.frontend.*
com.manytricks.leech.shared	Leech	Library/Application Support/Leech
com.manytricks.witch,com.manytricks.witchdaemon	Witch	Library/Application Support/Witch
com.mapbox.xcodeclangformat,com.mapbox.xcodeclangformat.clang-format	XcodeClangFormat	
com.marvelprototyping.marvelmacos	Marvel	
com.massimobiolcati.irealbookmac	iReal Pro	
com.maxgoedjen.secretive,com.maxgoedjen.secretive.secretagent	Secretive	
com.mcneel.rhinoceros	Rhino 8|Rhinoceros	
com.mdhero.app,com.mdhero.app.quicklook	MDHero	
com.meldaproduction.mpluginmanager	MPluginManager	Library/Application Support/MeldaProduction/Downloader|Library/Application Support/MeldaProduction/Menu|Library/Application Support/MeldaProduction/MPluginManager
com.melodics.melodics.updates	Melodics	Library/Application Support/Melodics|Library/Caches/Melodics
com.meta.virtualdesktop.fileprovider,com.oculus.xr2dsd.telemetry	Meta Quest Virtual Display	Library/Application Support/Meta Quest Remote Desktop|Library/Application Support/Oculus Remote Desktop
com.mgtv.mgtv-macos	芒果TV	
com.michelf.black-light	BLack Light|Black Light	
com.michelf.sim-daltonism	Sim Daltonism	
com.microsoft.autoupdate.fba,com.microsoft.oneauth,com.microsoft.shared	Microsoft Auto Update	Library/Application Support/Microsoft AutoUpdate|Library/Caches/Microsoft|Library/Caches/Microsoft/uls|Library/Caches/Microsoft/uls/com.microsoft.autoupdate.fba|Library/Caches/Microsoft/uls/com.microsoft.autoupdate2
com.microsoft.autoupdate2,com.microsoft.word	Microsoft Word	Library/Application Support/Microsoft
com.microsoft.bing.wallpaper,com.microsoft.microsoftbingsearch	Bing Wallpaper	
com.microsoft.com.microsoft.rms-xpcservice,com.microsoft.errorreporting,com.microsoft.netlib.shipassertprocess,com.microsoft.office.setupassistant,com.microsoft.office365servicev2,com.microsoft.onenote.mac,com.microsoft.onenote.mac.shareextension,com.microsoft.openxml.excel.app,com.microsoft.outlook,com.microsoft.outlook.profilemanager,com.microsoft.powerpoint	Microsoft Office	Library/Application Support/Microsoft Update Assistant
com.microsoft.companyportalmac,com.microsoft.companyportalmac.ssoextension,group.com.microsoft.companyportalmac	Company Portal	Library/Caches/com.plausiblelabs.crashreporter.data/com.microsoft.CompanyPortalMac|Library/Caches/CompanyPortalCache
com.microsoft.copilot.dockmigration,com.microsoft.copilot.installmarker,com.microsoft.m365copilot	Microsoft Copilot	
com.microsoft.edgemac.wdgextension,com.microsoft.edgemac.widgets	Microsoft Edge	Library/Application Support/Microsoft|Library/Application Support/Microsoft Edge|Library/Application Support/Microsoft/EdgeUpdater|Library/Caches/Microsoft Edge|Library/Microsoft|Library/Microsoft/MicrosoftSoftwareUpdate/Actives/com.microsoft.edgemac
com.microsoft.edgemac.wdgextension.beta	Microsoft Edge Beta	Library/Application Support/Microsoft|Library/Application Support/Microsoft Edge Beta|Library/Application Support/Microsoft/EdgeUpdater|Library/Caches/Microsoft Edge Beta|Library/Microsoft|Library/Microsoft/MicrosoftSoftwareUpdate/Actives/com.microsoft.edgemac.Beta
com.microsoft.edgemac.wdgextension.canary	Microsoft Edge Canary	Library/Application Support/Microsoft|Library/Application Support/Microsoft Edge Canary|Library/Application Support/Microsoft/EdgeUpdater|Library/Caches/Microsoft Edge Canary|Library/Microsoft|Library/Microsoft/MicrosoftSoftwareUpdate/Actives/com.microsoft.edgemac.Canary
com.microsoft.edgemac.wdgextension.dev	Microsoft Edge Dev	Library/Application Support/Microsoft|Library/Application Support/Microsoft Edge Dev|Library/Application Support/Microsoft/EdgeUpdater|Library/Caches/Microsoft Edge Dev|Library/Microsoft|Library/Microsoft/MicrosoftSoftwareUpdate/Actives/com.microsoft.edgemac.Dev
com.microsoft.excel	Microsoft Excel	Library/Webkit/com.microsoft.Excel
com.microsoft.mc-classroommode	Classroom Mode for Minecraft	
com.microsoft.onedrive,com.microsoft.onedrive-mac,com.microsoft.onedrive.fileprovider,com.microsoft.onedrive.findersync,com.microsoft.onedrivelauncher,com.microsoft.onedrivestandaloneupdater,com.microsoft.onedriveupdater	OneDrive	Library/Application Support/FileProvider/com.microsoft.OneDrive.FileProvider|Library/Application Support/OneDrive|Library/Application Support/OneDriveUpdater|Library/Caches/com.plausiblelabs.crashreporter.data/com.microsoft.OneDrive|Library/Caches/com.plausiblelabs.crashreporter.data/com.microsoft.OneDriveStandaloneUpdater|Library/Caches/com.plausiblelabs.crashreporter.data/com.microsoft.OneDriveUpdater|Library/Caches/OneDrive|Library/Logs/OneDrive
com.microsoft.rdc.macos	Windows App	
com.microsoft.remotehelp	Microsoft Remote Help	
com.microsoft.skypeforbusinesstap,com.microsoft.skypeforbusinesstap.debuglogging	Skype for Business	Library/Application Support/Skype for Business
com.microsoft.teams	Microsoft Teams	Library/Application Support/Microsoft|Library/Application Support/Microsoft/Teams|Library/Application Support/Teams|Library/Logs/Microsoft Teams|Library/Logs/Microsoft Teams Helper (Renderer)
com.microsoft.teams2,ubf8t346g9.onedrivestandalonesuite	Microsoft Office BusinessPro	Library/Application Support/Microsoft Update Assistant|Library/Application Support/Microsoft/Teams|Library/Application Support/OneDrive|Library/Application Support/Teams|Library/Caches/com.plausiblelabs.crashreporter.data/com.microsoft.OneDriveStandaloneUpdater|Library/Caches/OneDrive|Library/Logs/Microsoft Teams|Library/Logs/OneDrive
com.microsoft.vscode	Visual Studio Code|Microsoft Visual Studio Code	.vscode|Library/Application Support/Code
com.middledrag.middledrag	MiddleDrag	Library/Application Support/MiddleDrag
com.mikemcquaid.minmaxcal	MinMaxCal	
com.mindjet.mindmanager	MindManager	Library/Application Support/Mindjet|Library/Application Support/MindManager
com.mirai.tech.chat	Mirai	.config/com.trymirai.cli|Library/Application Support/mirai
com.mixedinkey.mik-live	Mixed In Key Live	Library/Application Support/Mixedinkey
com.mojang.minecraftlauncher,com.mojang.minecraftlauncherupdater	Minecraft	Library/Application Support/Minecraft Launcher
com.monetplus.cardmanager,cz.monetplus.eob--anka-identifikace,cz.monetplus.eop.eop2v1czetokenapp,cz.monetplus.eop.eopczetokenapp	eObčanka	.config/eObcanka|.eObcanka_logs
com.monotype.monotype-fonts,com.monotype.notification-service	Monotype Desktop App	Library/Application Support/Monotype Fonts|Library/Logs/Monotype Fonts
com.moonshot.kimichat.share	Kimi|kimi	.kimi-webbridge|.kimi-work|Library/Application Support/kimi|Library/Application Support/kimi-desktop|Library/Caches/KimiAppCache|Library/Logs/kimi-desktop
com.mothersruin.apparency.qlpreviewextension	Apparency	
com.mothersruin.suspiciouspackageapp.qlpreview,com.mothersruin.xpcservice.updatechecker	Suspicious Package	
com.motu.coreuac.dextmgr	Motu M-Series	
com.movist.movistpro.movistsafariextension	Movist Pro	Library/Application Support/Movist Pro
com.mti.monotype-skyfonts,com.mti.monotype-skyfontshelper	SkyFonts	Library/Application Support/sf|Library/Fonts/skyfonts-google
com.multimodalsolutions.taphouse.widget,group.com.multimodalsolutions.taphouse	Taphouse	Library/Application Support/Taphouse|Library/Caches/Taphouse
com.murgaa	MurGaa Random Mouse Clicker|Random Mouse Clicker	
com.mutedeck.mac,com.mutedeck.mutedeck	Mutedeck	Library/Application Support/mutedeck
com.mysticalbits.lookaway.shared	LookAway	Library/Application Support/LookAway|Library/Caches/SentryCrash/LookAway
com.naiveapps.juxtacode.juxtacodehighlightservice,com.naiveapps.juxtacode.juxtacodelocalchangesservice	JuxtaCode	Library/Caches/SentryCrash/JuxtaCode
com.naps2.desktop	NAPS2	.config/NAPS2
com.nashaofu.shell360	Shell360	Library/Logs/com.nashaofu.shell360|Library/Webkit/com.nashaofu.shell360
com.natfrp.launcher.ui	SakuraLauncher	
com.neilsardesai.battery-buddy-helper	Battery Buddy	
com.nektony.funter-siii.findersyncext,group.com.nektony.funter-siii,group.com.nektony.maccleaner-pro-siii	Funter 7|Funter	
com.nektony.maccleaner-pro-sii	Nektony MacCleaner Pro	
com.nektony.startupdiskfull,group.com.nektony.app-cleaner-siii	App Cleaner 10|Nektony App Cleaner & Uninstaller	
com.neo4j.relate	Neo4j Desktop 2|Neo4j Desktop	Library/Application Support/Neo4j Desktop|Library/Logs/Neo4j Desktop
com.neohtop.dev	NeoHtop	
com.netease.uuremote,com.netease.uuremote.server,com.netease.uuremote.updater	UU Remote	Library/Application Support/UURemote|Library/sensorsanalytics-com.netease.uuremote.server-distinct_id.plist|Library/sensorsanalytics-com.netease.uuremote.server-first_day.plist
com.networkweather.nwx.macos	Network Weather	Library/Application Support/NetworkWeather|Library/Logs/NetworkWeather
com.newtek.application-mac-ndi-scanconverter,com.newtek.application-mac-ndi-studiomonitor,com.newtek.ndi-tools,com.newtek.test-patterns-mac-	NDI Tools	
com.nexon.plug	Nexon Plug	Library/Application Support/MapleStory
com.nextchaptersoftware.unblockedhub,com.nextchaptersoftware.unblockedhub.helper	Unblocked	Library/Application Support/Unblocked
com.nextcloud.desktopclient,com.nextcloud.desktopclient.fileproviderext,com.nextcloud.desktopclient.findersyncext	Nextcloud	Library/Application Support/Nextcloud|Library/Caches/Nextcloud|Library/Preferences/Nextcloud
com.nextcloud.desktopclient.fileprovideruiext	Nextcloud Virtual Files	Library/Application Support/Nextcloud|Library/Caches/Nextcloud|Library/Preferences/Nextcloud
com.ninxsoft.lowprofile	Low Profile	
com.ninxsoft.mist,com.ninxsoft.mist.helper	Mist	
com.nisus.nisusthesaurus	Nisus Thesaurus	
com.noart.scrapp	Scrapp	
com.nomachine.nxdock	NoMachine	
com.nomic-ai.gpt4all	GPT4All	Library/Application Support/GPT4All|Library/Application Support/nomic.ai/GPT4All
com.nonpolynomial.intifacecentral	Intiface Central	
com.nonstrict.bezelappletvhelper,com.nonstrict.bezeldalservice	Bezel	
com.nordlocker.macos,com.nordlocker.macos.launcher,group.com.nordlocker.macos.firebase	NordLocker	
com.nordsec.nordpass.safari.extension	NordPass	Library/Application Support/NordPass|Library/Caches/nordpass-updater
com.nordvpn.macos,com.nordvpn.macos.nordvpnlauncher,com.nordvpn.nordvpn,group.com.nordvpn.macos.firebase	NordVPN	Library/Logs/NordVPN
com.nordvpn.macos.teams,group.com.nordlayer.macos	NordLayer	
com.nousresearch.hermes.setup	Hermes Agent|Hermes Agent Desktop	.cache/hermes-pycache|.hermes|Library/Application Support/Hermes|Library/Caches/hermes-setup|Library/Caches/hermesbundled-updater
com.novation.play	Novation Play	Library/Application Support/Novation/Play
com.nperf.nperf	nPerf	Library/Application Support/nPerf
com.nspektor.macos.calendar-366-ii-mini	Calendar 366 II	Library/Application Support/Calendar 366 II
com.ntfstool.pro.fskit	NTFSTool Pro	Library/Application Support/NTFSTool Pro|Library/Logs/NTFSTool Pro
com.ntwind.clipaste-launchatloginhelper	Clipaste	
com.ntwind.remote.clipboard-launchatloginhelper	Clipboard Remote	
com.ntwind.remote.gallery-launchatloginhelper	Gallery Remote	
com.ntwind.remote.screenshot-launchatloginhelper	Screenshot Remote	
com.ntwind.remote.upload-launchatloginhelper	Upload Remote	
com.nuclearplayer	Nuclear	Library/Application Support/nuclear|Library/Logs/com.nuclearplayer|Library/Logs/nuclear|Library/Preferences/nuclear.plist
com.nvidia.gfnpc.mall.helper.renderer	GeForceNOW|NVIDIA GeForce NOW	Library/Application Support/NVIDIA|Library/Application Support/NVIDIA/GeForceNOW|Library/Caches/NVIDIA|Library/Caches/NVIDIA/GeForceNOW
com.oaktree.accordance.path.txt	Accordance|Accordance Bible Software	Library/Application Support/Accordance|Library/Preferences/Accordance Preferences
com.objective-see.blockblock,com.objectivesee.blockblock	BlockBlock	
com.objective-see.filemonitor	FileMonitor	
com.objective-see.kextviewr	KextViewr	
com.objective-see.processmonitor	ProcessMonitor	
com.objective-see.whatsyoursign,com.objective-see.whatsyoursignext.findersync	What's Your Sign?	
com.ohanaware.sleepaid-help,com.ohanaware.sleepaidrg2	Sleep Aid	
com.okatbest.boop	Boop	
com.okta.mobile,com.okta.mobile.auth-service-extension,group.com.okta.mobile.firebase,group.okta.verify.shared	Okta Verify	
com.oliverpeate.bluesnooze-launchatloginhelper	Bluesnooze	Library/Application Support/Bluesnooze
com.omnigroup.omnifocus,com.omnigroup.omnisoftwareupdate	OmniFocus	Library/Caches/Metadata/com.omnigroup.OmniFocus*
com.omnigroup.omnioutliner6,com.omnigroup.omnioutliner6.thumbnails	OmniOutliner	
com.omnigroup.omnisoftwareupdate.osucheckservice	OmniDiskSweeper	
com.omnissa.horizon.client.mac,com.omnissa.horizon.keyboard,com.omnissa.horizonapp	Omnissa Horizon Client	.omnissa|Library/Application Support/Omnissa Horizon Client|Library/Logs/Omnissa|Library/Logs/Omnissa Horizon Client
com.omz-software.vidl.vidl-safariextension	ViDL|ViDL for Mac	Library/Application Support/ViDL
com.oneminutegames.xcodecleaner	DevCleaner	
com.onevcat.kingfisher.imagecache.repobaravatars	RepoBar	Library/Application Support/RepoBar|Library/Caches/RepoBar
com.openai.atlas.web	ChatGPT Atlas	Library/Application Support/OpenAI/ChatGPT Atlas
com.openai.chat.widgets,group.com.openai.chat	ChatGPT Classic	Library/Application Support/ChatGPT|Library/Caches/ChatGPTHelper|Library/Preferences/ChatGPTHelper.plist
com.openai.sky.cuaservice.cli	ChatGPT	.codex|Library/Application Support/Codex|Library/Application Support/OpenAI/Codex|Library/Caches/Codex|Library/Logs/com.openai.codex
com.opencodex.desktop.widget	OpenCodex	.opencodex|.opencodex-desktop
com.openmindt.berrycast.helper,com.openmindt.berrycast.helper.gpu,com.openmindt.berrycast.helper.plugin,com.openmindt.berrycast.helper.renderer	Berrycast	Library/Application Support/berrycast-desktop|Library/Logs/Berrycast|Library/Logs/berrycast-desktop
com.oray.remote	SunloginControl	
com.oray.sunlogin.macclient	Sunlogin Client	Library/Application Support/AweSun
com.osmates.osmates.daemon,com.osmates.osmates.worker	OSMates	Library/Application Support/OSMates|Library/Caches/OSMates
com.ospfranco.sol-launchatloginhelper	Sol	
com.owncloud.desktopclient,com.owncloud.desktopclient.findersyncext	ownCloud	Library/Application Support/ownCloud|Library/Preferences/ownCloud
com.oxygen.odriveapp,com.oxygencloud.odrive	odrive	.odrive
com.oxygenxml	oXygen XML Editor	
com.oxygenxml.developer	oXygen XML Developer	
com.p5sys.jump.connect	Jump Desktop Connect	Library/Caches/com.plausiblelabs.crashreporter.data/com.p5sys.jump.connect|Library/Caches/Jump Desktop|Library/Caches/Jump Desktop/jump.connect
com.paceap.eden.iloklicensemanager,com.paceap.iloklicensemanager	iLok License Manager	Library/Logs/Eden
com.pagico.mac.pagico-extension-for-safari	Pagico	Library/Application Support/Pagico|Library/PagicoHelpers
com.pais.handy	Handy	Library/Logs/com.pais.handy
com.paloaltonetworks.prismaaccessbrowserupdater,com.talon-sec.work	Prisma Access Browser	Library/Application Support/PAB|Library/Caches/PAB|Library/PAB
com.panayotis.jubler.config,com.panayotis.jubler.config.old	Jubler	Library/Application Support/Jubler|Library/Caches/Jubler|Library/Logs/Jubler.log
com.panic.nova.novaquicklookpreview,com.panic.nova.novaquicklookthumbnail	Nova|Panic Nova	
com.paragon-software.extfs,com.paragon-software.extfs.fsapp,com.paragon-software.extfs.fsmenuapp,com.paragon-software.extfs.notification-agent	extFS for Mac by Paragon Software	
com.paragon-software.ntfs,com.paragon-software.ntfs.fsapp,com.paragon-software.ntfs.fsmenuapp,com.paragon-software.ntfs.notification-agent	Microsoft NTFS for Mac by Paragon Software	
com.parallels.desktop	Parallels Desktop	.parallels_settings|Library/Caches/Parallels Software|Library/Caches/Parallels Software/Parallels Desktop|Library/Logs/parallels.log|Library/Parallels|Library/Parallels/Applications Menus|Library/Parallels/Downloads|Library/Parallels/Parallels Desktop|Library/Preferences/com.parallels.Parallels Desktop Events.plist|Library/Preferences/com.parallels.Parallels Desktop Statistics.plist|Library/Preferences/com.parallels.Parallels Desktop.plist|Library/Preferences/Parallels
com.parallels.toolbox	Parallels Toolbox	Library/Logs/ParallelsToolbox|Library/Logs/prl.toolbox.ceplog.log|Library/Logs/prl.toolbox.ceplog.xml
com.pascal.freeruler	Free Ruler	
com.pauldavis.crest.sync-journal	Crest	Library/Application Support/Crest|Library/Caches/Crest
com.paulpacifico.shutterencoder	Shutter Encoder	
com.petal.app	Petal	Library/Logs/Petal
com.peterborgapps.smultron	Smultron	
com.philandro.anydesk.frontend,com.philandro.anydesk.helper,com.philandro.anydesk.service	AnyDesk	.anydesk
com.phoenix-dev.setresx	Dwarf Fortress LMP (Lazy Mac Pack)	Library/Preferences/Lazy Mac Pack.plist
com.picotech.picoscope7	PicoScope	.local/share/Pico Technology
com.picotech.picoscope7tnmbeta	PicoScope beta	.local/share/Pico Technology
com.pigigaldi.pock.qlpockwidget	Pock	Library/Application Support/Pock
com.pilotmoon.dropshelf	Dropshelf	
com.pingidentity.pingid,com.pingidentity.pingid.pcclient	PingID	Library/Logs/PingID
com.piriform.ccleaner	Piriform CCleaner	Library/Application Support/CCleaner
com.plausiblelabs.crashreporter.data	TextBuddy	Library/Caches/CloudKit/com.clickontyler.TextBuddy|Library/Caches/com.plausiblelabs.crashreporter.data/com.clickontyler.TextBuddy
com.playstation.remoteplay	PS Remote Play	Library/Application Support/Sony Corporation/PS Remote Play|Library/Application Support/Sony Corporation/PS4 Remote Play
com.plugdata.plugdatastandalone,plugdata.settings	PlugData	Library/Caches/PlugData|Library/PlugData
com.pokerstars.pokerstars.net	PokerStars	Library/Application Support/PokerStars|Library/Caches/PokerStars|Library/Logs/PokerStars
com.pololu.pavr2.app	Software for Pololu AVR Programmer v2	
com.positivegrid.biasfx2standalone	Positive Grid Bias FX 2	Library/Application Support/PositiveGrid/BIAS_FX2.settings|Library/Logs/PositiveGrid/BIAS_FX2
com.pot-app.desktop	pot|Pot	
com.pratikkumar.airserver-mac.airserver	AirServer	
com.prezi.prezicast,com.prezi.prezivideo.vcam	Prezi Video	
com.privat.vpn.binarycookie	PrivateVPN	
com.privateinternetaccess.vpn,com.privateinternetaccess.vpn.support-tool.com.privateinternetaccess.vpn	Private Internet Access	
com.privax.osx.provpn,com.privax.osx.provpn.helper	HMA! VPN	
com.prolific.cdc.plcdcfsdriver,com.prolific.plvcdriver	Prolific USB to Serial Cable driver	
com.prosfotnet.idwifimanager,com.prosoftnet.idrive,com.prosoftnet.idrivedaemon,com.prosoftnet.idrivemonitor,idrive.finder,idrive.finderpluginapp,idrive.finderpluginapp.idrivefindersync	iDrive	Library/Application Support/IDriveforMac
com.proxyman.iconappmanager.userdefaults,com.proxyman.nsproxy	Proxyman	.proxyman*|Library/Application Support/Proxyman|Library/Caches/com.plausiblelabs.crashreporter.data/com.proxyman.NSProxy|Library/Caches/Proxyman
com.prusa3d.slic3r	PrusaSlicer	Library/Application Support/PrusaSlicer
com.ps.downloader	Progressive Downloader	Library/Application Support/Progressive Downloader Data
com.purevpn.app.mac,group.com.purevpn.app.mac.firebase	PureVPN	
com.purplecover.anylist.mac.recipe-import	AnyList	Library/Logs/AnyList
com.qnap.qsync,com.qnap.qsync.findersync	Qnap Qsync	
com.qnap.qudedupextool	Qnap QuDedup Extract Tool	Library/Application Support/QNAP|Library/Application Support/QNAP/QuDedup Extract Tool|Library/Preferences/QNAP|Library/Preferences/QNAP/QuDedup Extract Tool.plist
com.qobuz.downloader	Qobuz Downloader	Library/Caches/SentryCrash/Qobuz Downloader
com.qoder.app.stable	Qoder	.qoder
com.qodercn.app.stable	Qoder CN	.qoder-cn|Library/Caches/qoder-cn-updater
com.qotoqot.qbservelogin	Qbserve	Library/Application Support/Qbserve
com.quark.clouddrive.desktop,com.quark.clouddrive.macinstaller	Quark Cloud Drive	Library/Application Support/QuarkCloudDrive|Library/Caches/QuarkCloudDriveInstaller|Library/Logs/QuarkCloudDrive
com.quip.desktop.quick-look-preview	Quip	
com.qvacua.vimr.menuitems	VimR	
com.radiosilenceapp.client	Radio Silence	Library/Application Support/Radio Silence
com.ranchero.netnewswire-evergreen.subscribe-to-feed,group.com.ranchero.netnewswire-evergreen	NetNewsWire	Library/Application Support/NetNewsWire
com.ravensburger.tiptoimanager	tiptoi Manager	Library/Caches/com.plausiblelabs.crashreporter.data/com.ravensburger.tiptoimanager
com.raycast.agents.updater	Raycast Agents	.config/raycast-agents|Library/Caches/Raycast Agents Updater|Library/Caches/SentryCrash/Raycast Agents|Library/Caches/SentryCrash/Raycast Agents Updater|Library/Logs/com.raycast.agents
com.raycast.macos.accessibility,com.raycast.macos.browserextension,com.raycast.macos.pasteboard,com.raycast.macos.shared,com.raycast.shared	Raycast	.config/raycast|Library/Application Support/.com.raycast.macos.backups|Library/Caches/SentryCrash/Raycast|Library/Caches/SentryCrash/Raycast Accessibility|Library/Logs/com.raycast.macos
com.readdle.pdfexpert-mac.widgets	PDF Expert	Library/Application Support/PDF Expert|Library/PDF Expert
com.readdle.sparkdesktop.share	Spark Desktop|Spark	Library/Application Support/Spark Desktop|Library/Caches/Spark Desktop|Library/Logs/Spark Desktop
com.realmacsoftware.rapidweaver	RapidWeaver	
com.realmacsoftware.squash3	Squash|squash	
com.realtek.app.rtl815xethernet	Realtek RTL815x Ethernet	
com.realvnc.rvncconnect	RealVNC Connect	Library/Logs/vnc
com.realvnc.vnclicensewiz,com.realvnc.vncserver	Real VNC Server	
com.realvnc.vncviewer	RealVNC Connect Viewer	.vnc|Library/Application Support/rvnc|Library/Logs/vnc
com.red-sweater	MarsEdit	
com.red.red-tether	REDCINE-X PRO	Library/Application Support/red
com.redlex.mellel	Mellel 6|Mellel	Library/Application Support/Mellel 6
com.regularrateandrhythm.rowmotehelper-helper	Rowmote Helper	
com.reinvented.keep-it-indexing,com.reinvented.keep-it-metadata	Keep It	
com.reolink.app.client	Reolink|Reolink Client	Library/Application Support/reolink|Library/Logs/reolink
com.resilio.sync.finderextension,group.com.resilio.sync	Resilio Sync	Library/Application Support/Resilio Sync
com.resolume.arena	Resolume Arena	Library/Logs/Resolume Arena
com.retroactive.retroactive	Retroactive	
com.rightfontapp.rightfont	RightFont	Library/Application Support/RightFont|Library/Logs/RightFont*
com.rileytestut.altserver-launchatloginhelper	AltServer	
com.ringcentral.glip	RingCentral	Library/Application Support/RingCentral|Library/Logs/RingCentral
com.riotgames.leagueoflegends.gameclient,com.riotgames.leagueoflegends.leagueclient,com.riotgames.leagueoflegends.leagueclientux,com.riotgames.leagueoflegends.leagueclientuxhelper	League of Legends	Library/Application Support/Riot Games|Library/Application Support/Riot Games/Install League of Legends|Library/Application Support/Riot Games/League of Legends|Library/Logs/Riot Games/Install League of Legends na
com.rknightuk.trackerzapper-launchatloginhelper	TrackerZapper	
com.rlxone.equinox	Equinox	
com.robinebers.openusage.telemetry	OpenUsage	Library/Application Support/OpenUsage|Library/Caches/com.plausiblelabs.crashreporter.data/com.robinebers.openusage|Library/Logs/OpenUsage
com.roblox.robloxplayer.menubar	RobloxPlayer|Roblox	Library/Logs/Roblox|Library/Roblox
com.robotsandpencils.xcodesapp	Xcodes	
com.rode.rodecastercomp	RODECaster App	
com.rode.rodecentral	Rode Central	
com.rode.rodeconnect	Rode Connect	
com.rode.rodeunify	RØDE Unify	
com.rode.rodevirtualchannels	RODE Virtual Channels	
com.ryanthomson.nightfall	Nightfall	
com.safeincloud.safe-in-cloud.osx,com.safeincloud.safe-in-cloud.osx.safari-extension	SafeInCloud Password Manager	
com.safervpn.osx.smb	Perimeter 81	Library/Caches/Perimeter 81
com.samsung.magician	Samsung Magician Software	Library/Application Support/Samsung Magician|Library/Application Support/Samsung/Samsung Magician
com.sanskar.blurscreen	BlurScreen	
com.sap.openjdk.jconsole	SapMachine OpenJDK Development Kit	
com.scaleft.scaleft	Okta Advanced Server Access	Library/Application Support/ScaleFT|Library/Logs/ScaleFT
com.schoolcraft.willbereplacedbyqmake,com.schoolcraft.worksheetcrafter.wscquicklook,com.schoolcraft.worksheetcrafter.wscthumbnail	WorksheetCrafter	Library/Application Support/WorksheetCrafter|Library/Preferences/com.schoolcraft.Worksheet Crafter.plist
com.scootersoftware.beyondcompare.bcfinder	Beyond Compare	Library/Application Support/Beyond Compare*
com.screenkite.mac.screenkitepreviewextension,com.screenkite.mac.screenkitethumbnailextension	ScreenKite	Library/Application Support/ScreenKite|Library/Caches/com.crashlytics.data/com.screenkite.mac|Library/Logs/ScreenKite
com.seafile.seadrive,com.seafile.seadrive.findersync,com.seafile.seadrive.fprovider	Seadrive	.seadrive
com.seafile.seafile-client.findersync	Seafile Client	
com.sena.senabluetoothdevicemanager,com.sena.senadevicemanager	Sena Bluetooth Device Manager	
com.sessionwatcher.app.sparkle,com.sessionwatcher.app.widgets,com.sessionwatcher.app.writer,group.com.sessionwatcher.app	SessionWatcher	Library/Application Support/SessionWatcher
com.setapp.desktopclient.setappagent,com.setapp.desktopclient.setappagent.findersyncext	Setapp	Library/Application Support/Setapp*|Library/Logs/Setapp
com.shade.shade,com.shade.sync	Shade	.shade|Library/Application Support/Shade|Library/Logs/Shade|Library/Logs/ShadeFS XPC Service
com.shirtpocket.superduper4.menu,com.shirtpocket.superduper4.shared	SuperDuper!	Library/Application Support/SuperDuper!
com.shortcutlabs.flicmac	Flic	
com.sibersystems.roboform.roboformservice,com.sibersystems.roboform.safari-companion,com.sibersystems.roboformmac.rfcredentialprovider,com.sibersystems.roboformmac.safariappextension	RoboForm	Library/Application Support/RoboForm|Library/Caches/com.crashlytics.data/com.SiberSystems.RoboForm|Library/Caches/com.crashlytics.data/com.SiberSystems.RoboForm.RoboFormService|Library/Caches/io.fabric.sdk.mac.data/com.SiberSystems.RoboForm|Library/Caches/io.fabric.sdk.mac.data/com.SiberSystems.RoboForm.RoboFormService
com.siden.sidex	SideX	.sidex
com.sids.displaybuddy-launchatloginhelper,com.sids.displaybuddy.displaybuddywidget,group.com.sids.displaybuddy	DisplayBuddy	
com.sigmaos.sigmaos.macos	SigmaOS	
com.signaltalk.mji.macos	Maru-Jan	
com.silabs.cp210x	Silicon Labs VCP Driver	Library/Log|Library/Log/silabs_vcp_installer.log
com.silhouettesoftware.silhouette-studio	Silhouette Studio	
com.silicondust.hdhomerun	HDHomeRun	
com.simonlou.billy.billymailextension,group.com.simonlou.billy	Billy	
com.sketchup.layout.2027,com.sketchup.layout.2027.layoutthumbnailextension,com.sketchup.sketchup.2027,com.sketchup.sketchup.2027.sketchupthumbnailextension,com.sketchup.stylebuilder.2027	SketchUp	Library/Application Support/SketchUp 2027|Library/Preferences/Trimble.SketchUp-Helper.(Renderer).plist
com.skype.skype.shareagent	Skype	Library/Address Book Plug-Ins/SkypeABCaller.bundle|Library/Address Book Plug-Ins/SkypeABChatter.bundle|Library/Address Book Plug-Ins/SkypeABDialer.bundle|Library/Address Book Plug-Ins/SkypeABSMS.bundle|Library/Application Support/Microsoft/Skype for Desktop|Library/Application Support/Skype|Library/Application Support/Skype Helper|Library/Application Support/T/SkypeRT|Library/Caches/com.plausiblelabs.crashreporter.data/com.skype.skype
com.slashy.email.calendar-widget	Slashy	Library/Application Support/slashyemail
com.smallstep.agent.token	Smallstep Agent	
com.snoize.snoizemidi	MIDI Monitor	
com.soduto.soduto,com.soduto.sodutolauncher	Soduto	
com.softissimo.reversocontext,com.softissimo.reversocontext.macosapp.helper,com.softissimo.reversoexchange,group.com.softissimo.reversoexchange	Reverso	
com.softraid.softraid_am_9	SoftRAID	Library/LaunchDaemons/com.OWC.HelperTool.RepairSRTool.plist|Library/LaunchDaemons/com.softraid.softtraidd.plist
com.softtenebraslux.qlfitsgenerator	QLFits	
com.softube.console1osd_release,org.softube.com.softubecentral	Softube Central	Library/Application Support/Softube*|Library/Logs/Softube Central
com.sogou.inputmethod.sogou,com.sogou.sgassistpanel,com.sogou.sogouinstaller,com.sogou.sogoupreference	Sogou Input Method	.sogouinput|Library/Application Support/Sogou|Library/Application Support/Sogou/EmojiPanel|Library/Application Support/Sogou/InputMethod|Library/Caches/SogouServices
com.solidstatelogic.ssl360	SSL 360	Library/Application Support/SSL 360
com.soma-zone.launchcontrol.shared	LaunchControl	Library/Application Support/LaunchControl|Library/Logs/LaunchControl
com.sonosaurus.paulxstretch	PaulXStretch	Library/Application Support/PaulXStretch|Library/Application Support/PaulXStretch3
com.sonosaurus.sonobus	SonoBus	Library/Application Support/SonoBus
com.sony.com.sony.viewer,com.sony.edit,com.sony.eula-pp-checker,com.sony.imagingedgedesktop,com.sony.remote,com.sony.viewer	Sony Imaging Edge Desktop	Library/Application Support/Imaging Edge|Library/Application Support/Imaging Edge Desktop
com.sony.imagingedge.iew	Sony Imaging Edge Webcam	
com.soundtoys.removesoundtoys	Soundtoys	
com.sovapps,com.sovapps.launchatloginhelper	Mia for Gmail	
com.speedyhill.emmetapp-launchatloginhelper	emmetapp	
com.splashtop.splashtop-streamer	Splashtop Streamer	Library/Application Support/Splashtop Streamer
com.splashtop.stb.macosx	Splashtop Business	Library/Application Support/Splashtop Business
com.splashtop.stp.macosx	Splashtop Personal	Library/Application Support/Splashtop Personal
com.splasm.audiobookbuilder	Audiobook Builder	
com.splice.splice	Splice	
com.stairways.keyboardmaestro.editor,com.stairways.keyboardmaestro.engine	Keyboard Maestro	Library/Application Support/Keyboard Maestro|Library/Logs/Keyboard Maestro
com.stclairsoft.defaultfolderx	Default Folder X	Library/Application Support/.com.stclairsoft
com.stclairsoft.jettison.appstore	Jettison	Library/Application Support/Jettison
com.steelseries.gg.client,com.steelseries.gg.uninstaller,com.steelseries.steelseries-gg	SteelSeries GG 108	Library/Application Support/steelseries-gg-client
com.steinberg-dorico6.dialoggeometry,com.steinberg.audiofilehandler.mpg3,com.steinberg.audiofilehandler.xiph,com.steinberg.baios,com.steinberg.coreaudio2asio,com.steinberg.dorico,com.steinberg.dorico6,com.steinberg.mediaservice,com.steinberg.videoengine,com.steinberg.vst3.doricobeep,com.steinberg.vst3.pluginset.vstaudioengine,com.steinberg.vst3.vstaudioengine,com.steinberg.vstplugmanager,net.steinberg.crashlog-uploader,net.steinberg.dorico_extractaudio	Dorico	Library/Application Support/CloudDocs/session/containers/iCloud.com.steinberg.iosdorico*|Library/Application Support/Steinberg/Dorico 6|Library/Caches/Dorico 6|Library/Caches/Steinberg/Dorico|Library/Preferences/Dorico 6 AudioEngine
com.steinberg.halionlibrarymanager	Steinberg Library Manager	Library/Preferences/Steinberg Library Manager
com.steinberg.steinbergactivationmanager,com.steinberg.steinberglicenseengine	Steinberg Activation Manager	Library/Application Support/Steinberg/Activation Manager|Library/Caches/Steinberg Activation Manager
com.steinberg.vst3.halionsonicstandalone,com.steinberg.vst3.metronome	HALion Sonic	Library/Audio/Presets/Steinberg Media Technologies/HALion Sonic|Library/Preferences/HALion Sonic|Library/Preferences/HALion Sonic Standalone
com.steipete.codexbar.widget	CodexBar	.codexbar|Library/Application Support/CodexBar|Library/Caches/CloudKit/com.steipete.codexbar|Library/Caches/CodexBar|Library/Preferences/codexbar.plist
com.steipete.vibemeter	VibeMeter	
com.stengo.deskpad	DeskPad	
com.stockbit.desktop	Stockbit	.stockbit
com.stonerl.thaw.menubaritemservice,com.stonerl.thaw.thawcontrols	Thaw	Library/Application Support/Thaw|Library/Logs/Thaw
com.stremio.stremio-shell-macos	Stremio	Library/Application Support/Smart Code ltd|Library/Application Support/stremio-server|Library/Caches/Smart Code ltd
com.subsembly.banking4	Banking 4	
com.sun.electric	Electric VLSI Design System	
com.superace.updf.mac.file	UPDF	Library/Caches/UPDF|Library/Caches/UPDF Installer
com.superhighfives.pika-launchatloginhelper	Pika	Library/Application Support/Pika
com.superlist.superlist.app	Superlist	Library/Caches/superlist_sounds
com.superultra.homerowlauncher	Homerow	
com.surfshark.vpn.direct,com.surfshark.vpnclient.macos.direct	Surfshark	
com.surteesstudios.bartender.revenuecat	Bartender 7|Bartender	Library/Application Support/Bartender 7
com.suwayomi.tachidesksorayomi	Sorayomi|Tachidesk Sorayomi	
com.sweetpproductions.colorwell	ColorWell	
com.sweetpproductions.cookie.app	Cookie	
com.sweetpproductions.desktoputility	DesktopUtility	
com.sweetpproductions.hides	Hides	
com.sweetpproductions.sessionrestore.extension	SessionRestore	
com.sweetpproductions.tunetag	TuneTag	
com.sweetpproductions.wifispoofapp	WiFiSpoof	
com.swiftlydetecting.agent	Mac Monitor	Library/Application Support/Mac Monitor
com.swinsian.swinsianartworktagreader,com.swinsian.swinsianchapterreader	Swinsian	Library/Application Support/Swinsian
com.swipeware.enfusegui	EnfuseGUI	
com.symantec.vip-access	Symantec VIP Access	
com.sync.desktop.findersync	Sync	
com.syncrosoft.lcc	eLicenser Control Center	
com.synology.cloudstation,com.synology.cloudstationui,com.synology.cloudstationui.fileprovider,com.synology.synologydrive,com.synology.synologydrive.cloudstationui,com.synology.synologydrive.finderhelper,com.synology.synologydrive.finderhelper.findersync,group.com.synology.cloudstationui,io.com.synology.cloudstationui	Synology Drive	Library/Application Support/FileProvider/com.synology.CloudStationUI.FileProvider|Library/Application Support/SynologyDrive
com.synology.photos	Synology Image Assistant	Library/Application Support/Synology Image Assistant|Library/Logs/Synology Image Assistant
com.synology.svsclient-surveillancestationclient	Synology Surveillance Station Client	Library/Application Support/SynologySurveillanceStationClient|Library/Preferences/com.synology.Surveillance Station Client.plist
com.tableau.caching,com.tableau.registration,com.tableau.tableau-2026.3,com.tableausoftware.maptiles,com.tableausoftware.tableaudesktop	Tableau Desktop	Library/Tableau
com.tableau.tableau-prep-tableau-2026-3,com.tableausoftware.tableauprep,com.tableausoftware.tabminerva	Tableau Prep	Library/Application Support/Tableau Prep Builder 2026.3.3|Library/Tableau
com.tableausoftware.tableaureader	Tableau Reader	Library/Tableau
com.tablecruncher.tablecruncher	Tablecruncher	
com.taperlabs.shadow.v23	Shadow	Library/Application Support/Shadow/App Runtime|Library/Application Support/Shadow/Logs|Library/Application Support/Shadow/Models|Library/Caches/shadow-desktop-updater
com.tapzapp.tapforms-mac	Tap Forms Mac 5|Tap Forms 5	
com.tarma.popmac	Harzing Publish or Perish	Library/Application Support/Publish or Perish|Library/Preferences/Publish or Perish.json
com.tastycocoabytes.cocoapacketanalyzer.cpaqlext,com.tastycocoabytes.cocoapacketanalyzer.cpaqlspotlightimporter	CocoaPacketAnalyzer|Cocoa Packet Analyzer	Library/Application Support/CocoaPacketAnalyzer
com.tavotto.tavotto	Tavotto	Library/Application Support/Tavotto|Library/Logs/com.tavotto.tavotto
com.tcelectronic.toneprint	TonePrint	Library/Application Support/TonePrint
com.tclementdev.timemachineeditor.application	TimeMachineEditor	Library/Logs/TimeMachineEditor
com.teamrizu.outfox	OutFox	Library/Application Support/Project OutFox|Library/Caches/Project OutFox|Library/Logs/Project OutFox|Library/Preferences/Project OutFox
com.teamviewer,com.teamviewer.teamviewer,com.teamviewer.teamvieweruninstaller	TeamViewer	Library/Application Support/TeamViewer|Library/Caches/TeamViewer|Library/Logs/TeamViewer
com.teamviewer.blizz.preferences,com.teamviewer.blizz.preferences.machine	TeamViewerMeeting	
com.teamviewer.teamviewer.preferences,com.teamviewer.teamviewerhost	TeamViewer Host	Library/Application Support/TeamViewer Host|Library/Logs/TeamViewer
com.tencent.bugly	VooV Meeting	Library/Application Support/com.tencent.rqd/com.tencent.tencentmeeting|Library/com.tencent.tencentmeeting
com.tencent.chatterflypreference,com.tencent.chatterflytaskmanager,com.tencent.inputmethod.chatterfly,com.tencent.inputmethod.yuanbao.settings,com.tencent.yuanbao.installtype	Chatterfly	Library/Application Support/Chatterfly|Library/Caches/ChatterflyServices|Library/Logs/Chatterfly|Library/Preferences/ChatterflyServices.plist
com.tencent.foxmail	Foxmail	
com.tencent.inputmethod.wetype	WeType	Library/Application Support/WeType|Library/Caches/WeType
com.tencent.lemonmonitor	Tencent Lemon|Tencent Lemon Cleaner	Library/Logs/LemonMonitor.log|Library/Logs/Tencent Lemon.log|Library/Preferences/LemonMonitor_packet.dat|Library/Preferences/Tencent Lemon_packet.dat
com.tencent.localserver2,com.tencent.qq.share,com.tencent.screencapture2	QQ	
com.tencent.start.mac.start.stgame	START	.START
com.tencent.wemeet.filedelta	TencentMeeting|Tencent Meeting	Library/com.tencent.meeting
com.tencent.weworkmac.dev,com.tencent.weworkmac.ipchelper,com.tencent.weworkmacdebug,com.tencent.weworkmacuidev	企业微信|WeChat Work	
com.tencent.workbuddy.mac.wechatshare	WorkBuddy	.workbuddy|Library/Application Support/WorkBuddy
com.tencent.xinwechat.miniprogram,com.tencent.xinwechat.wechatmacshare	WeChat|WeChat for Mac	
com.tencent.yuanbao.shareextension	元宝|Yuanbao	
com.tencent.yybmac.contextmenu.finder,com.tencent.yybmac.engine,com.tencent.yybmac.healthagent,com.tencent.yybmac.screenshot,com.tencent.yybmac.wine.engine	YYBMacApp|腾讯应用宝	Library/com.tencent.yybmac|Library/Logs/com.tencent.yybmac
com.terramaster.tnaspc5.native.nativehelperhost.nativehelperprovider	TNAS PC	Library/Application Support/TerraSync|Library/Application Support/TNAS PC
com.teymz.wealthfolio	Wealthfolio	Library/Logs/com.teymz.wealthfolio
com.thebrain.dekutron.quickthoughtshare	TheBrain 15|TheBrain	
com.thomasricouard.curiosity	Curiosity	
com.thomsonresearchsoft.endnote,com.thomsonreuters.endnotecustomizer	EndNote	Library/Application Support/EndNote|Library/Services/ENService.app|Library/Spotlight/EndNote.mdimporter
com.ti.et.smartview.tismartviewce84.app	TI SmartView CE Emulator Software for the TI-84 Plus Family	Library/Logs/Texas Instruments/TI-SmartView CE for the TI-84 Plus Family
com.tidal.desktop	TIDAL	Library/Application Support/TIDAL|Library/Logs/TIDAL
com.tidgi.app	TidGi	Library/Application Support/TidGi
com.tinyspeck.slackmacgap.slackcallsservice	Slack	Library/Application Support/Slack|Library/Logs/Slack
com.titanium.onyx.update	OnyX	Library/Logs/OnyX.log|Library/Preferences/OnyX.plist
com.tobiasfertig.slate	Slate|Slate (arm64)	.slate|.slate.js
com.tolaria.app	Tolaria	.config/com.tolaria.app
com.tone3000.tone3000	TONE3000	Library/Application Support/TONE3000|Library/Logs/TONE3000|Library/TONE3000
com.topazlabs.topaz-video,com.topazlabs.topazvideofcp.xpcservice	Topaz Video	Library/Application Support/Topaz Labs LLC/Topaz Video|Library/Caches/Topaz Labs LLC/Topaz Video|Library/Preferences/com.topazlabs.Topaz Video.plist
com.topazlabs.topaz-video-ai	Topaz Video AI	Library/Application Support/Topaz Labs LLC/Topaz Video AI|Library/Caches/Topaz Labs LLC/Topaz Video AI|Library/Preferences/com.topazlabs.Topaz Video AI.plist
com.topazlabs.topazgigapixel	Topaz Gigapixel	Library/Application Support/Adobe/Lightroom/External Editor Presets/TopazGigapixel.lrtemplate|Library/Application Support/Affinity Photo 2/Plugins/TopazGigapixel.plugin|Library/Application Support/Capture One/Plug-ins/TopazGigapixel.coplugin|Library/Application Support/Topaz Labs LLC/Topaz Gigapixel|Library/Caches/Topaz Labs LLC/Topaz Gigapixel|Library/Preferences/com.topazlabs.Topaz Gigapixel.plist
com.topazlabs.topazgigapixelai	Topaz Gigapixel AI	Library/Application Support/Adobe/Lightroom/External Editor Presets/TopazGigapixelAI.lrtemplate|Library/Application Support/Affinity Photo 2/Plugins/TopazGigapixelAI.plugin|Library/Application Support/Capture One/Plug-ins/TopazGigapixelAI.coplugin|Library/Application Support/Topaz Labs LLC/Topaz Gigapixel AI|Library/Caches/Topaz Labs LLC/Topaz Gigapixel AI|Library/Preferences/com.topaz-labs-llc.Topaz Gigapixel AI.plist|Library/Preferences/com.topazlabs.Topaz Gigapixel AI.plist
com.topazlabs.topazphoto,com.topazlabs.topazphotoplugin	Topaz Photo	Library/Application Support/Adobe/Lightroom/External Editor Presets/TopazGigapixel.lrtemplate|Library/Application Support/Adobe/Lightroom/Modules/Topaz Photo.lrplugin|Library/Application Support/Affinity Photo 2/Plugins/TopazGigapixel.plugin|Library/Application Support/Capture One/Plug-ins/TopazGigapixel.coplugin|Library/Application Support/Topaz Labs LLC/Topaz Photo|Library/Caches/Topaz Labs LLC/Topaz Photo|Library/Preferences/com.topazlabs.Topaz Photo.plist
com.topazlabs.topazphotoai,com.topazlabs.topazphotoaiplugin	Topaz Photo AI	Library/Application Support/Adobe/Lightroom/External Editor Presets/TopazPhotoAI.lrtemplate|Library/Application Support/Adobe/Lightroom/Modules/Topaz Photo AI.lrplugin|Library/Application Support/Affinity Photo 2/Plugins/TopazPhotoAI.plugin|Library/Application Support/Capture One/Plug-ins/TopazPhotoAI.coplugin|Library/Application Support/Topaz Labs LLC/Topaz Photo AI|Library/Caches/Topaz Labs LLC/Topaz Photo AI|Library/Preferences/com.topaz-labs-llc.Topaz Photo AI.plist|Library/Preferences/com.topazlabs.Topaz Photo AI.plist
com.topre.rfrapplication,com.topre.rfsoftwarer3	REALFORCE for Mac	
com.tourbox.ui.launch	TourBox Console	Library/Application Support/TourBox Console|Library/Application Support/TourBox Console BAK
com.trae	Trae	.trae|Library/Application Support/Trae
com.trankynam.gotiengviet	GoTiengViet	
com.transcend.jetdrivetoolbox-v2	JetDrive Toolbox	
com.tresorit.mac.fileprovider,com.tresorit.mac.tresoritextension	Tresorit	Library/Application Support/Tresorit
com.tritium-legal.tritium	tritium|Tritium	
com.tuguidragos.peel.cli,com.tuguidragos.peel.finderextension	Peel	Library/Application Support/Peel|Library/Logs/Peel
com.tunnelbear,group.com.tunnelbear.main.datacontainer	TunnelBear	Library/Application Support/TunnelBear|Library/Caches/com.crashlytics.data/com.tunnelbear.mac.TunnelBear|Library/Caches/com.plausiblelabs.crashreporter.data/com.tunnelbear.mac.TunnelBear|Library/Caches/io.fabric.sdk.mac.data/com.tunnelbear.mac.TunnelBear|Library/Logs/TunnelBear
com.tuxera.filesystems.ntfs.agent,com.tuxera.tuxera-ntfs,com.tuxera.tuxeradiskmanager	Tuxera NTFS	
com.tuxera.sdcardformatter	SD Formatter	
com.twingate,com.twingate.macos,com.twingate.macos.tunnelprovider,group.com.twingate	Twingate	
com.twocanoes.dfu-blaster-pro	DFU Blaster Pro	
com.twocanoes.mds.sync	MDS	Library/Application Support/MDS|Library/Logs/com.twocanoes.mds.log
com.twocanoes.winclone10	Winclone	Library/Application Support/Winclone|Library/Logs/Winclone
com.twonky.server.twonky	Twonky Server	
com.tyme-app,com.tyme-app.tyme3-macos.direct-widget	Tyme	
com.typewhisper.mac.transcribe-action,com.typewhisper.mac.widgets	TypeWhisper	Library/Application Support/TypeWhisper
com.ugee.pentablet,com.ugee.pentabletdriverpro,com.ugee.pentabletinfo,com.ugee.uninstallpentablet	XPPen PenTablet	Library/Application Support/PenTablet
com.ui.uid.desktop	UniFi Identity Enterprise	Library/Logs/UI
com.ui.uid.standard-desktop	UniFi Identity Endpoint	Library/Logs/com.ui.uid.standard-desktop
com.unity.bugreporterv2,com.unity3d.unityeditor,com.unity3d.unityeditor5.x,unity.defaultcompany	Unity Editor	Library/Application Support/Unity*|Library/Logs/Unity|Library/Unity
com.unxsist.jetpilot	JET Pilot	
com.utmapp,com.utmapp.qemuhelper	UTM	
com.valerijs.boguckis.gumroad.textsniper-launchatloginhelper	TextSniper	Library/Application Support/TextSniper
com.valvesoftware.steam.helper,com.valvesoftware.steam.helper.eh	Steam	Library/Application Support/Steam|Library/Application Support/Steam/Steam.AppBundle
com.vbaudio.vbcablecontrolpanel	VB-CABLE Virtual Audio Device	
com.veertu.ankaview	Anka Virtualization	.anka|Library/Application Support/Veertu|Library/Application Support/Veertu/Anka|Library/Logs/Anka
com.vercel.cli	Vercel CLI	.now
com.versionsapp.shared,com.versionsapp.v3.finder	Versions	Library/Application Support/Versions
com.veszelovszki.cmdr.finder-extension	Cmdr	Library/Logs/com.veszelovszki.cmdr
com.viber.osx.macvibershare	Viber	Library/Application Support/ViberPC|Library/Caches/SentryCrash/Viber|Library/Caches/Viber Media S.à r.l
com.vinayak.supasidebar	supasidebar|SupaSidebar	Library/Application Support/supasidebar
com.virtualdesktop.streamer	Virtual Desktop Streamer	Library/Application Support/VirtualDesktop
com.vmdanilov.optimage.cfg	Optimage	
com.vorssaint.utils.finder-new-file	Vorssaint	
com.w.paper-launchatloginhelper	pap.er	
com.wacom,com.wacom.wacomtablet,com.wacom.wacomtouchdriver	Wacom Tablet	
com.waseem.tempbox	TempBox|Tempbox	
com.wcastelli.silicon-info	Silicon Info	
com.wdc.branded.security	WD Security	
com.wearezeta.zclient.mac,com.wearezeta.zclient.mac.helper	Wire	
com.wilbertliu.mumu-x-launchatloginhelper	Mumu X	
com.withopal.opalmacos.revenuecat.etags	Opal	Library/Caches/com.crashlytics.data/com.withopal.opalmacos
com.witt-software.rocket-typist,com.witt-software.rocket-typist-2.share-text-with-rocket-typist	Rocket Typist	Library/Application Support/Rocket Typist|Library/Caches/com.plausiblelabs.crashreporter.data/com.witt-software.Rocket-Typist-2
com.wondershare.helper_compact,com.wondershare.pdfelement.pdfelementwidgets,com.wondershare.pdfelement.shareextension	PDFelement|Wondershare PDFelement for Mac	Library/Caches/PDFelement
com.wozniakpawel.pairpods	PairPods	
com.writer-computer	Writer	
com.x-rite.i1profiler	i1Profiler	
com.xk72.charles.config	Charles	Library/Application Support/Charles
com.xrite.cameracalibration	ColorChecker Camera Calibration	Library/Application Support/X-Rite|Library/Application Support/X-Rite/ColorCheckerCameraCalibration|Library/Logs/CameraCalibrationLogger.txt|Library/Logs/CameraCalibrationPluginLogger.txt
com.xsplit.vcam	XSplit VCam	Library/Application Support/XSplit/VCam
com.xunlei.thunder.loginsdk,com.xunlei.thunder.thunder-extension	Thunder	Library/Application Support/Thunder
com.xunyong.hapigo.findermenu,group.com.xunyong.hapigosharing	HapiGo	Library/Application Support/Hapigo|Library/Caches/Hapigo
com.yandex.docs.document	Yandex Document	Library/Application Support/Yandex Document|Library/Logs/Yandex Document
com.yes24.macebook	YES24_eBook|YES24eBook	
com.yojam.app.nativehost,com.yojam.app.safariextension,com.yojam.app.shareextension,group.org.yojam.shared	Yojam	.config/yojam|Library/Application Support/Yojam|Library/Logs/Yojam
com.youdao.note.youdaonotemac	有道云笔记|youdaonote	Library/Application Support/ynote-desktop|Library/Logs/ynote-desktop|Library/Preferences/ynote-desktop.plist
com.youdao.youdaodict,com.youdao.youdaodict.youdaofileextension	网易有道翻译|YoudaoDict	Library/com.youdao.YoudaoDict
com.youlean.standalone.youlean-loudness-meter	Youlean Loudness Meter	Library/Application Support/Youlean/Youlean Loudness Meter*
com.yourcompany.cool-retro-term.cool-retro-term	cool-retro-term|Cool Retro Term	Library/Application Support/cool-retro-term|Library/Caches/cool-retro-term
com.yourcompany.heimdall-frontend	Heimdall Suite	
com.yourcompany.qt3dviewer,org.qt-project.qt3dstudio	Qt 3D Studio	Library/Application Support/The Qt Company|Library/Application Support/The Qt Company/Qt 3D Studio|Library/Preferences/com.the-qt-company.Qt 3D Studio.plist|Library/Preferences/io.qt.Qt 3D Viewer.plist
com.yubico.yubioath	Yubico Authenticator	
com.zack40x.crest.safari	Crest	.copilot/hooks/crest.json|Library/Application Support/Crest
com.zengobi.curio.curio-quick-look-	Curio	Library/Application Support/Curio
com.zennaware.cornerstone	Cornerstone	
com.zeroonetwenty.blueharvest	BlueHarvest	
com.zerotier.zerotier-one	ZeroTier One	
com.zfdang.calendar	WanNianLi	
com.zive.kiwi.loginhelper,com.zive.kiwi.share	Kiwi for Gmail	Library/Application Support/Kiwi for Gmail
com.zoho.cliq	Zoho Cliq	Library/Application Support/Zoho Cliq|Library/Logs/Zoho Cliq
com.zohosync.workdrive	Zoho WorkDrive	.zohoworkdrive|Library/Application Support/Zoho WorkDrive
com.zwift.zwiftlauncher	Zwift	Library/Application Support/Zwift
cool.wins.winshelper	Wins	Library/Application Support/Wins|Library/PreferencePanes/Wins.prefPane
copyq.log	CopyQ	.config/copyq|Library/Application Support/copyq
corp.sap.powermonitor	Power Monitor	
corp.sap.privileges	Privileges	
cx.ring	Jami	Library/Application Support/jami
cz.tescosw.nativeapp.cryptong	Crypto Native App NG	Library/Application Support/Chromium/NativeMessagingHosts/cz.tescosw.nativeapp.crypto.json|Library/Application Support/Google/Chrome/External Extensions/pjohlogcennenjhkfclfgaganagadkkm.json|Library/Application Support/Google/Chrome/NativeMessagingHosts/cz.tescosw.nativeapp.crypto.json|Library/Application Support/Microsoft Edge/External Extensions/mhhmkoogppocgeaedlcikkhenhagbmnj.json|Library/Application Support/Microsoft Edge/NativeMessagingHosts/cz.tescosw.nativeapp.crypto.json|Library/Application Support/Mozilla/NativeMessagingHosts/cz.tescosw.nativeapp.crypto.json
ddddxxx.lyricsxhelper,group.ddddxxx.lyricsx	LyricsX	
de.appsolute.mamp,de.appsolute.mamppro	MAMP	Library/Application Support/appsolute
de.codingmonkeys.subethaedit.macfull	SubEthaEdit	
de.decomposer.sitala,sitala.settings,sitalastandalone.settings	Sitala	Library/Application Support/Sitala
de.devolo.dlan.cockpit	Devolo dLAN Cockpit	
de.fau.rrze.networksharemounter.doge.state	Network Share Mounter	
de.holtwick.mac.homebrew.receipts2.receiptsshareextension	Receipts Space	Library/Caches/ReceiptsExport|Library/Logs/Receipts/de_holtwick_mac_homebrew_Receipts2*
de.jabc.cinco.meta.product.product	Cinco	
de.monospc.lightkey	Lightkey	Library/Application Support/Lightkey|Library/Logs/Lightkey OLA.log
de.nick-friedrich.launchie	Launchie	
de.pascalbraband.slidepilot.document-configuration,de.pascalbraband.slidepilot.freedownload	SlidePilot	
de.rme-audio.digicheck.help,de.rme-audio.digicheckng	DigiCheck NG	Library/Application Support/RME DigiCheck
de.sidneys.pb-for-desktop.helper,de.sidneys.pb-for-desktop.helper.gpu,de.sidneys.pb-for-desktop.helper.plugin,de.sidneys.pb-for-desktop.helper.renderer	PB for Desktop	Library/Application Support/PB for Desktop|Library/Application Support/ShipIt_stderr.log|Library/Application Support/ShipIt_stdout.log|Library/Logs/PB for Desktop
de.wfs-apps.neofinder.quicklaunch.cache,de.wfs-apps.neofinder.statusbar	NeoFinder	Library/Application Support/NeoFinder
de.zettelkasten.thearchive.quickentryhelper	The Archive	Library/Application Support/TheArchive|Library/Logs/TheArchive
dev.adrian.ishare.sharemenuext,dev.adrian.ishare.widgets,group.dev.adrian.ishare	ishare	
dev.ajkueterman.unclack	Unclack	
dev.athas.app	Athas	Library/Logs/com.code.athas|Library/Logs/dev.athas.app
dev.ensan.inputmethod.azookeymac,group.dev.ensan.inputmethod.azookeymac	azooKey	
dev.firezone.firezone,dev.firezone.keep-firezone-running	Firezone	
dev.foxglove.studio.quicklook	Foxglove	Library/Application Support/Foxglove|Library/Application Support/Foxglove Studio
dev.hibara.attachecase	AttacheCase	Library/Application Support/AttacheCase
dev.jaysce.spaceman-launchatloginhelper	Spaceman	
dev.lapce.lapce-stable	Lapce	.lapce|Library/Application Support/Lapce
dev.newspicel.sdrmm	SDRmm|SDR--	
dev.petdex.desktop-native	Petdex	.petdex|Library/Logs/dev.petdex.desktop-native
dev.spiegl.flyingcarpet	FlyingCarpet|Flying Carpet	
dev.strata.app.archiveservice,dev.strata.app.sparkle	Strata Files	
dev.tabletist.tabletist	Tabletist	.tabletist
dev.telari.reader.quicklook	Telari	.config/telari
dev.vencord.vesktop.shipit	vesktop|Vesktop	Library/Application Support/vesktop
dev.warp	Warp	.warp|Library/Logs/warp.log*
digital.slovensko.autogram	autogram	Library/Application Support/Autogram
dignicy.extradock.lifecycle	extraDock|ExtraDock	Library/Application Support/ExtraDock
dj.studio	DJ.Studio	Library/Logs/DJ.Studio
doc.md-preview.quick-look,sh.pluk.md-preview.quick-look	Markdown Preview	
dwarves.blurred,dwarves.blurredlauncher	Blurred	
dwarves.microsniff,dwarves.microsnifflauncher	Micro Sniff	
edrlab.thoriumreader	Thorium|Thorium Reader	
edu.berkeley.boinc,edu.berkeley.boinc.finish-install	Berkeley Open Infrastructure for Network Computing	Library/Application Support/BOINC|Library/Preferences/BOINC Manager Preferences
edu.harvard.mgh.nmr.freeview	FreeSurfer	
ee.dawn.shichizip.compressaction,ee.dawn.shichizip.openinshichizipaction,ee.dawn.shichizip.revealinfilemanageraction,ee.dawn.shichizip.smartquickextractaction,vnm753y3jx.shichizip	ShichiZip	
ee.dawn.shichizipzs.compressaction,ee.dawn.shichizipzs.openinshichizipaction,ee.dawn.shichizipzs.revealinfilemanageraction,ee.dawn.shichizipzs.smartquickextractaction	ShichiZip ZS	
email.bloop.app.sparkle,email.bloop.app.widget	Bloop.email	.config/bloop
eph.magicavoxel	MagicaVoxel	
epp.package.jee	Eclipse|Eclipse JEE|Eclipse IDE for Java EE Developers	
es.gob.afirma	AutoFirma	.afirma|Library/Application Support/AutoFirma
eu.exelban.stats.launchatlogin,eu.exelban.stats.widgets	Stats	Library/Application Support/Stats
eu.miln.movie-splitter	Movie Splitter|Miln Movie Splitter	
eu.opencloud.desktopclient,eu.opencloud.desktopclient.findersyncext	OpenCloud Desktop	Library/Application Support/OpenCloud|Library/Preferences/OpenCloud
fedoraproject.org	FedoraMediaWriter|Fedora Media Writer	
finalshellinstall.all	FinalShell	Library/FinalShell
fm.last.scrobbler,last.fm	Last.fm|Last.fm Scrobbler	Library/Logs/Last.fm
fr.arievanboxel.fmail2	FMail2	
fr.arievanboxel.fmail3	FMail3	
fr.chachatelier.pierre.latexit.appex	LaTeXiT	
fr.read-write.submariner	Submariner	
fr.whitebox.packages	Packages	
glass.kagerou.phosphene.extension,glass.kagerou.phosphene.wallpaper-extension	Phosphene	Library/Application Support/Phosphene
gov.nasa.giss.panoply.prefs.xml	Panoply|Panoply netCDF, HDF and GRIB Data Viewer	
group.app.bramble.desktop	Bramble	Library/Logs/app.bramble.desktop
group.app.butterkit	ButterKit-Direct-3.4.01-macOS|ButterKit	
group.app.cyan.markedit	MarkEdit	
group.app.macpacker	MacPacker	
group.bot.hedy	Hedy|Hedy AI	
group.com.algoritmico.passepartout	Passepartout	
group.com.arthur.markdownviewer	MacMD Viewer	
group.com.ascoware.get-iplayer-automator	Get iPlayer Automator	Library/Application Support/Get iPlayer Automator|Library/Logs/Get iPlayer Automator
group.com.chocoford.excalidraw	ExcalidrawZ	
group.com.codybrom.blankie	Blankie	Library/Application Support/Blankie
group.com.criminalbird.typeface	Typeface	
group.com.elgato.wavelink3	Elgato Wave Link	Library/Logs/ElgatoWaveLink|Library/Logs/WaveLink
group.com.emby.mobile	Emby	
group.com.getharvest.harvest	Harvest	Library/Application Support/Harvest|Library/Caches/Harvest|Library/Logs/Harvest
group.com.hachipoo.dockside	Dockside	
group.com.iggsoftware.banktivity.library	Banktivity	
group.com.jinghaoshe.qspace.pro.shared	QSpace Pro	
group.com.lexfriedman.g-as-in-gnome	Gnome	Library/Application Support/Gnome
group.com.macitbetter.betterzip	BetterZip	
group.com.mimestream.mimestream	Mimestream	
group.com.nebula.clashmi	Clash Mi	Library/Application Support/clashmi
group.com.nebula.karing	Karing	
group.com.netease.macmail	MailMaster|NetEase Mail Master	
group.com.riverside.macapp.shared,rvs-riverside.fm-mac,rvs-riverside.fm.riverside-helper	Riverside|Riverside Studio	
group.freshbits.proxygen	Proxygen	
group.h3p.neon-vision-editor	Neon Vision Editor	Library/Application Support/NeonVisionEditor|Library/Logs/NeonVisionEditorUpdater.log
group.io.robbie.homeassistant,io.robbie.homeassistant	Home Assistant	
group.ltd.anybox.folderpreview.pro,ltd.anybox.folderpreview.pro	Folder Preview Pro	
group.me.daneden.zeitgeist.shared	Zeitgeist	
group.monal	Monal	
group.net.ccxvii.spatterlight	Spatterlight	
group.net.edgeservices.secure-pipes	Secure Pipes	Library/Application Support/Secure Pipes|Library/Caches/Secure Pipes
group.net.shinystone.okjson,net.shinystone.okjson	OK JSON	
group.net.whatsapp.family,group.net.whatsapp.whatsapp.private,group.net.whatsapp.whatsapp.shared,group.net.whatsapp.whatsappsmb.shared	WhatsApp	
group.net.yuandev.onexray.se,net.yuandev.onexray.se,net.yuandev.onexray.se.tun	OneXraySE|OneXray	
group.org.codeberg.theoden8.webspace,org.codeberg.theoden8.webspace	Webspace	
group.org.cogx.cog	Cog	Library/Application Support/Cog
group.org.sbarex.qlmarkdown,org.sbarex.qlmarkdown.qlextension,org.sbarex.qlmarkdown.shortcut-extension	QLMarkdown|sbarex QLMarkdown	Library/Application Support/QLMarkdown|Library/QuickLook/QLMarkdown.qlgenerator
group.org.sbarex.syntaxhighlight,org.sbarex.sourcecodesyntaxhighlight.quicklookextension,org.sbarex.sourcecodesyntaxhighlight.shortcutcommand	Syntax Highlight	Library/Application Support/Syntax Highlight
group.pm.there.there	There	Library/Application Support/There|Library/Logs/There
group.skula.wblock	wBlock	Library/Application Support/wBlock
group.tech.baye.openai,tech.baye.opencat.revenuecat	OpenCat	Library/Application Support/OpenCat|Library/Caches/CloudKit/tech.baye.OpenCat|Library/Caches/com.crashlytics.data/tech.baye.OpenCat|Library/Caches/SentryCrash/OpenCat
group.w5364u7yzb.io.tailscale.shared,io.tailscale.ipn.macos.network-extension,io.tailscale.ipn.macsys,io.tailscale.ipn.macsys.login-item-helper,io.tailscale.ipn.macsys.share-extension,io.tailscale.ipn.macsys.widgets	Tailscale	
group.wang.jianing.app.openinterminal,wang.jianing.app.openinterminal.openinterminalfinderextension	OpenInTerminal	Library/Logs/OpenInTerminal
group.witt-software.com.pdf-squeezer	PDF Squeezer	
group.ws.stash.app,ws.stash.app,ws.stash.app.mac-launchatloginhelper,ws.stash.app.mac.dashboard	Stash	Library/Application Support/Stash
imageoptimresults.db	ImageOptim	
in.sinew.enpass-desktop	Enpass	Library/Caches/com.plausiblelabs.crashreporter.data/in.sinew.Enpass-Desktop
incident.io	incident.io	
info.eurocomp.timing2.fallback,info.eurocomp.timinghelper.infoextractorservice	Timing	
info.marcel-dierkes.keepingyouawake.launcher	KeepingYouAwake	
internxt.internxtdesktop.sync	Internxt Drive	.internxt-desktop|Library/Application Support/internxt-drive|Library/Logs/Internxt Drive|Library/Logs/internxt-drive
io.agentsview.desktop	AgentsView	.agentsview|Library/Caches/agentsview|Library/Logs/io.agentsview.desktop
io.appmakes.paletro.preferences,io.appmakes.paletrolaunchhelper	Paletro	Library/Application Support/Paletro|Library/Application Support/Paletro Preferences
io.appvolume	AppVolume	Library/Application Support/AppVolume
io.bitfocus.buttons	Bitfocus Buttons	Library/Application Support/Bitfocus Buttons
io.bluewallet.bluewallet	BlueWallet	
io.coressh,io.coressh.ssh,io.coressh.tunnel-direct	Core Tunnel	
io.ente.auth.mac	Ente Auth	
io.fadel.batteries.batteriestodayextension,io.fadel.batteries.widget	Batteries	
io.fadel.missioncontrolplus.preferences	Mission Control Plus	Library/Application Support/Mission Control Plus
io.fata.shibata.cpuinfo	cpuinfo	
io.flown.airdashn	AirDash	
io.flutterflow.flutterflow	FlutterFlow Studio|FlutterFlow	
io.geph.geph-electron	Geph	Library/Application Support/gephgui5
io.getpurge.app.intents	Purge	Library/Application Support/Purge
io.github.baoliandeng.macos,io.github.baoliandeng.macos.transparentproxy	BaoLianDeng	Library/Application Support/mihomo
io.github.fzlzjerry.ohmyshot.share	OhMyShot	
io.github.gopher64.gopher64	Gopher64	
io.github.halo.linkliar	LinkLiar	
io.github.openlistteam.openlist,io.github.openlistteam.openlist.desktop,io.github.openlistteam.openlist.service.bundle	OpenList-Desktop|OpenList Desktop	Library/Application Support/OpenList Desktop|Library/Application Support/openlist-service-config|Library/Logs/OpenList Desktop
io.github.opentoonz.opentoonz	OpenToonz	Library/Caches/OpenToonz
io.github.zenolab124.monet.widget	Monet	.monet|Library/Logs/io.github.zenolab124.monet
io.jasperapp	Jasper	Library/Application Support/jasper
io.macadmins.pique	Pique	
io.macfuse.preferencepanes.macfuse	macFUSE	
io.mountainduck.fileprovider,io.mountainduck.findersync,io.mountainduck.loginitem	Mountain Duck	Library/Application Support/Mountain Duck|Library/Logs/Mountain Duck
io.natethompson.shiftyhelper	Shifty	Library/Caches/com.crashlytics.data/io.natethompson.Shifty|Library/Caches/io.fabric.sdk.mac.data/io.natethompson.Shifty
io.nekohasekai.screensharing	Open Screen Sharing	
io.nekohasekai.sfamt.standalone,io.nekohasekai.sfamt.standalone.share,io.nekohasekai.sfavt,io.nekohasekai.sfavt.standalone	SFM	
io.netbird.client	NetBird	Library/Application Support/netbird
io.privado.main.tunnel,io.privado.main.widget	PrivadoVPN	Library/Application Support/PrivadoVPN|Library/Caches/PrivadoVPN|Library/Logs/PrivadoVPN
io.scottlabs.remanager	reManager	Library/Application Support/reManager
io.sevendegrees.juicy,io.sevendegrees.juicy.direct.juicywidgets	Juicy	Library/Application Support/Juicy
io.testfully.app	Testfully	Library/Logs/io.testfully.app
io.unobserved.furtherance	Furtherance	
io.wwdc.app.transcriptindexingservice	WWDC	Library/Application Support/WWDC
is.danny.astroeditor	Astro Editor	Library/Logs/is.danny.astroeditor
itksnap.org	ITK-SNAP	
jacklandrin.onlyswitch.onlywidget	Only Switch|OnlySwitch	Library/Application Support/OnlySwitch|Library/OnlySwitch
jcsalterego.sky	Sky	
jetbrains.jetprofile.asset	PhpStorm|JetBrains PhpStorm	Library/Application Support/JetBrains/consentOptions|Library/Application Support/JetBrains/PhpStorm2026.3|Library/Caches/JetBrains/PhpStorm2026.3|Library/Logs/JetBrains/PhpStorm2026.3
jp.co.artman21.jeditomega	Jedit Ω	Library/Application Support/JeditOmega|Library/JeditOmega
jp.co.canon.ij.pesp.group,jp.co.canon.myimagegarden	Canon My Image Garden	
jp.co.celsys.clipstudio,jp.co.celsys.clipstudiopaint.lippreview,jp.co.celsys.clipstudiopaint.lipthumbnail	Clip Studio Paint	Library/Application Support/CELSYS|Library/CELSYS
jp.co.clover-japon.cloverchordsystems2	Clover Chord Systems	
jp.co.dnp.hontoformac	honto|honto view app	
jp.co.elecom,jp.co.elecom.mouseassistant,jp.co.elecom.mouseassistantui	ELECOM Mouse Assistant	Library/Application Support/elecom_mouse_assistant_ui|Library/Application Support/jp.co.ELECOM/MouseAssistant|Library/Caches/jp.co.ELECOM/MouseAssistant
jp.co.fontworks.lets	LETS Desktop App	Library/Application Support/Fontworks/LETS
jp.co.morisawa.morisawadesktopmanager	Morisawa Desktop Manager	Library/Application Support/Morisawa Desktop Manager|Library/Application Support/MorisawaFonts|Library/Fonts/MorisawaFonts
jp.co.nikon.nx-studio	NX Studio	Library/Application Support/Nikon
jp.co.pfu.hhkb-keymap-tool	Happy Hacking Keyboard Keymap Tool	Library/Application Support/hhkb-keymap-tool
jp.co.pfu.hhkb-studio-keymap-tool	Happy Hacking Keyboard Studio Keymap Tool	Library/Application Support/hhkb-keymap-tool/Studio
jp.co.roland.zenbeats	Zenbeats	Library/Caches/com.juce.locks/juceAppLock_Roland Zenbeats
jp.co.sonymusicsolutions.moradownloader	Mora Downloader	Library/Application Support/moraDownloader
jp.co.yamaha.ux.syncroom,jp.co.yamaha.ux.syncroom.syncroom	SYNCROOM	
jp.go.jpki,jp.go.jpki.jpkisafariappextension,jp.go.jpki.jpkiupdateremindermain,jp.go.jpki.jpkiupdateremindersetting,jp.go.jpki.jpkiusercertservicemain,jp.go.jpki.jpkiutility	JPKI User Client Software	
jp.sourceforge.inputmethod.aquaskk,jp.sourceforge.inputmethod.aquaskk.preferences	AquaSKK	Library/Application Support/AquaSKK
justinhamilton.menu-bar-splitter,justinhamilton.menu-bar-splitter-autolaunch	Menu Bar Splitter	
kdeconnect.app	KDE Connect	Library/Application Support/kpeoplevcard/kdeconnect*|Library/Caches/kdeconnect*|Library/Preferences/kdeconnect|Library/Preferences/State/kdeconnect.appstaterc
keybase.electron,keybase.electronhelper	Keybase	Library/Application Support/Keybase|Library/Caches/Keybase|Library/Logs/Keybase*|Library/Preferences/keybase*
keyman.inputmethod.keyman	Keyman	
klayout.de	KLayout	.klayout
leits.meetingbar	MeetingBar	
linqpad9.beta.macos	LINQPad 9|LINQPad	Library/Application Support/.LINQPad|Library/Application Support/LINQPad
llc.turing.crystalfetch	CrystalFetch|Crystalfetch	
lunarproducticon.png	Lunar	Library/Application Support/Lunar|Library/Caches/Lunar
lycheeslicerconfig.json	LycheeSlicer|Lychee Slicer	Library/Application Support/LycheeSlicer|Library/Logs/LycheeSlicer
lyx-2.5	LyX	
maccatalyst.com.agiletortoise.mail-assistant	Mail Assistant	
maccatalyst.com.samabox.corona	Corona Tracker	
macgamestore.com	MacGameStore	Library/Application Support/.macgamestore
macintosh.js	macintosh.js	
matthewdavidson.yippy	Yippy	
me.guillaumeb.monitorcontrolhelper	MonitorControl	
me.metaebene.kugelblitz.preview,me.metaebene.kugelblitz.share	Kugelblitz	
me.morishin.xdeck	XDeck	
me.nabdev.iloader	iloader	
me.proton.pass.electron.xpcservice	Proton Pass	Library/Application Support/Proton Pass|Library/Logs/Proton Pass
me.timschneeberger.galaxybudsclient	GalaxyBudsClient	Library/Application Support/GalaxyBudsClient
me.villani.lorenzo.chai	Chai	
mega.mac.megashellextfinder	MEGAsync	
micro.blog	Micro.blog	Library/Caches/com.crashlytics.data/blog.micro.mac|Library/Caches/io.fabric.sdk.mac.data/blog.micro.mac
mo.com.sleeplessmind.kindavim-launchatloginhelper	kindaVim	Library/Application Support/kindaVim
mo.com.sleeplessmind.scrolla-launchatloginhelper	Scrolla	Library/Application Support/Scrolla
mobirise.com	Mobirise	Library/Application Support/Mobirise
mozillavpn.txt,org.mozilla.macos.firefoxvpn	Mozilla VPN	Library/Application Support/Mozilla/Mozilla VPN|Library/Caches/Mozilla VPN
mqtt.fx	MQTT.fx	Library/Application Support/MQTT-FX
name.abuchen.portfolio.product	PortfolioPerformance|Portfolio Performance	
name.tuley.jay.cd-to	cd to	
net.amiantos.pibar	PiBar	
net.ap-i.skychart	SkyChart	Library/Application Support/skychart
net.cooperi.pivy-agent	pivy	
net.defguard	Defguard Client	Library/Logs/Defguard
net.fedistar	fedistar	
net.filebot.filebot,net.filebot.filebot.app,net.filebot.ui	FileBot	
net.golbin.hop	HOP	Library/Logs/net.golbin.hop
net.java.openjdk.java	Microsoft Build of OpenJDK	
net.maxon.app-manager	Maxon App	Library/Application Support/Maxon|Library/Application Support/Red Giant|Library/Preferences/Maxon
net.maxon.cinema4d	Cinebench	Library/Preferences/MAXON
net.mediaarea.qctools.mac	QCTools	
net.mtgto.inputmethod.macskk,net.mtgto.inputmethod.macskk.fetchupdateservice,net.mtgto.inputmethod.macskk.skkservclient	macSKK	
net.mtjo.macstroke.findersyncextension	MacStroke	Library/Caches/MacStroke
net.mullvad.vpn	Mullvad VPN	Library/Application Support/Mullvad VPN|Library/Logs/Mullvad VPN
net.nutstore.nutstorejavabe,net.nutstore.osxapp,net.nutstore.osxapp.findersyncextension,net.nutstore.osxapp.nutstoreinstaller	Nutstore	
net.oldj.switchhosts	SwitchHosts	.SwitchHosts|Library/Application Support/SwitchHosts|Library/Logs/net.oldj.switchhosts|Library/Preferences/SwitchHosts.plist
net.poedit.poedit.cfg	Poedit	Library/Application Support/Poedit
net.raiblocks.rai_wallet.nano	Nano	Library/RaiBlocks
net.scribus	Scribus	Library/Application Support/Scribus|Library/Preferences/Scribus
net.shinyfrog.image2icon.templaterenderer,net.shinyfrog.templaterenderer	Image2Icon	
net.sodacore.repoz	RepoZ	.config/RepoZ|.config/sodacore studios
net.sonuscape.mouseless	Mouseless	Library/Application Support/Mouseless
net.sourceforge.cruisecontrol.ccmenu	CCMenu	
net.sourceforge.golly	Golly	Library/Application Support/Golly
net.sourceforge.skim-app.skim.bookmarks,net.sourceforge.skim-app.skim.quicklook-preview,net.sourceforge.skim-app.skim.quicklook-thumbnails	Skim	
net.sourceforge.vmpk.vmpk	vmpk|VMPK	
net.steinberg.elicenser.installer.steinbergdownloadassistant,net.steinberg.elicenser.steinbergdownloadassistant	Steinberg Download Assistant	Library/Application Support/Steinberg/Download Assistant|Library/Logs/Steinberg/Download Assistant
net.tapas-software.buildsettingextractor	BuildSettingExtractor	
net.torguard.torguarddesktopqt	TorGuard	
net.yanue.v2rayu.launcher	V2rayU	.V2rayU|Library/Logs/V2rayU.log
nihalsharma.clock-bar	Clock Bar	
nkq4hj66px.sequel-ace	Sequel Ace	
nl.transip.stack	stack|STACK	Library/Application Support/STACK
nl.ultimaker.cura.dmg	UltiMaker Cura	.cura|Library/Application Support/cura|Library/Caches/Ultimaker B.V./Ultimaker-Cura|Library/Logs/cura
nl.xs4all.gp.virtualii,nl.xs4all.gp.virtualii.viidiskviewerqlextension,nl.xs4all.gp.virtualii.viisavedstateviewerextension	Virtual ][	Library/Application Support/Virtual ][|Library/Caches/SentryCrash/Virtual ][
no.blogspot.rsyncui.widgetestimate	RsyncUI	
no.jotta.jottacloud.jottafinderextension	Jottacloud	Library/Application Support/Jottacloud|Library/Logs/Jottacloud.log
notepad.exe	Notepad.exe	Library/Autosave Information/Notepad.exe|Library/Caches/SentryCrash/Notepad.exe|Library/Notepad.exe
notfullin.com.macai	macai	
nu.eller.jt-bridge	JT-Bridge	
nz.jamsinclair.ballast-launchatloginhelper	ballast	
ob-xf.settings	OB-Xf	
openforiscollect-launcher.app	Open Foris Collect	
org.aplu.tigerjython-mac	TigerJython	
org.arrl.tqsl	Trusted QSL	.tqsl|Library/Preferences/tqslapp Preferences
org.asyar.app	asyar|Asyar	Library/Logs/org.asyar
org.b3log.siyuan.quicklook	SiYuan	.siyuan|Library/Application Support/SiYuan|Library/Application Support/SiYuan-Electron
org.bino3d.bino	Bino	
org.birdfont.birdfont	BirdFontNonCommercial|BirdFont	
org.bluej.bluej	BlueJ	
org.bonitasoft.studio.product	Bonita Studio Community Edition	
org.codechimp.ha-menu-launcher	HA Menu	
org.crosswire.eloquent.plist.lockfile	Eloquent	Library/Application Support/Eloquent|Library/Logs/Eloquent.log
org.dbvr.app.pro.product	dbvr	Library/DBeaverData
org.demoiselle.signer.serpro.desktop.main	Assinador Serpro	
org.doxygen.doxywizard	Doxygen	
org.exist	eXist-db	
org.factorcode.factor	Factor	
org.fiji,sc.fiji.cellcounter	Fiji	
org.foldingathome.fahcontrol,org.foldingathome.fahviewer	Folding@home	
org.freedownloadmanager.fdm6.launcher	Free Download Manager	Library/Application Support/Free Download Manager|Library/Application Support/Softdeluxe|Library/Application Support/Softdeluxe/Free Download Manager|Library/Caches/Softdeluxe|Library/Caches/Softdeluxe/Free Download Manager|Library/Preferences/com.softdeluxe.Free Download Manager.plist
org.freefilesync.freefilesync	FreeFileSync	Library/Application Support/FreeFileSync
org.godotengine.godot	Godot|Godot Engine	Library/Application Support/Godot|Library/Caches/Godot
org.gpgtools,org.gpgtools.gpg,org.gpgtools.gpgkeychain,org.gpgtools.gpgkeychainaccess,org.gpgtools.gpgservices	GPG Suite	Library/Application Support/GPGTools|Library/Frameworks/Libmacgpg.framework|Library/Mail/Bundles/GPGMail.mailbundle|Library/PreferencePanes/GPGPreferences.prefPane|Library/Services/GPGServices.service
org.gpgtools.gpgmail.upgrader	Free-GPGMail	Library/Mail/Bundles/Free-GPGMail_7.mailbundle
org.greenfoot.greenfoot	Greenfoot	
org.groestlcoin.bluewallet123	GRS BlueWallet	
org.idrix.veracrypt	VeraCrypt	Library/Application Support/VeraCrypt
org.insecure.zenmap	Zenmap	.zenmap
org.iqmol.iqmol	IQmol	
org.jabref.cli	JabRef	Library/Application Support/JabRef|Library/Logs/jabref
org.jdownloader.launcher	JDownloader	
org.jgrasp.jgrasp	jgrasp	Library/Application Support/jGRASP
org.jwz.xscreensaver.xscreensaverupdater	XScreenSaver	
org.jyutping.inputmethod.jyutping	Jyutping	
org.kde.labplot.savedstate	LabPlot	Library/Preferences/labplot2rc|Library/Preferences/LabPlotrc
org.khirviko.phoenix.launcher	Phoenix	
org.kicad,org.kicad-pcb	KiCad	Library/Application Support/kicad|Library/Caches/KiCad|Library/Preferences/kicad
org.languagetool.desktop.group,org.languagetool.desktop.shareextension	LanguageTool for Desktop	Library/Application Support/LanguageTool for Desktop
org.larus.qtspim	QtSpim	
org.leolabs.ableset.shipit	AbleSet	Library/Application Support/ableset|Library/Caches/ableset-updater|Library/Caches/ableset_controller
org.libcinder.tinderbox	Cinder	
org.localsend.localsendapp.shareextension	LocalSend	
org.macosforge.xquartz.x11,org.xquartz.x11	XQuartz	.fonts|.Xauthority|Library/Application Support/XQuartz|Library/Logs/X11|Library/Logs/X11/org.xquartz.log|Library/Logs/X11/org.xquartz.log.old
org.mixxx.mixxx	Mixxx	
org.n8gray.qlcolorcode	QLColorCode	
org.nixos.darwin-store,org.nixos.nix-daemon	flox	.cache/flox|.config/flox|.local/share/flox|.local/state/flox
org.nlogo.netlogo	NetLogo	
org.nteract.desktop	nteract	Library/Application Support/nteract|Library/Caches/nteract
org.opencpn	OpenCPN	Library/Logs/opencpn.log|Library/Preferences/opencpn
org.openemu.oexpccagent.agents	OpenEmu	Library/Application Support/OpenEmu|Library/Caches/OpenEmu
org.openlp.openlp	OpenLP	Library/Application Support/openlp
org.opensc-project.mac.opensctoken.opensctokenapp	OpenSC	
org.openscad.openscad	OpenSCAD-2021.01|OpenSCAD	
org.opensong.opensong	OpenSong	
org.opensourcephysics.cabrillo.tracker	Tracker	
org.openttd.openttd.jgrpp	OpenTTD|JGR's OpenTTD Patchpack	
org.openvanilla	OpenVanilla	Library/Application Support/OpenVanilla
org.openvanilla.mcbopomofo.mcbopomofoinstaller	McBopomofo	Library/Input Methods/McBopomofo.app
org.openvpn.client.app	OpenVPN Connect client	Library/Application Support/OpenVPN Connect|Library/Logs/OpenVPN Connect
org.otfried.ipe.ipe	Ipe	.ipe
org.ovito.ovito	Ovito|OVITO	
org.playentry.entry	entry	Library/Application Support/Entry|Library/Application Support/entry-hw
org.postgresql.preferences.servers	PostgresPrefs	Library/Logs/PostgreSQL
org.pqrs.karabiner-elements.settings,org.pqrs.karabiner-elements.updater,org.pqrs.karabiner-menu,org.pqrs.karabiner-notificationwindow,org.pqrs.karabiner-virtualhiddevice-manager	Karabiner Elements	.config/karabiner|.local/share/karabiner|Library/Application Support/Karabiner-Elements
org.ptpwebcam.ptpwebcamagent	PTP Webcam	
org.puimula.voikkospellservice	VoikkoSpellService	Library/Spelling/Finnish
org.pythonmac.unspecified.aviatrixvpnclient	Aviatrix VPN Client	Library/Aviatrix|Library/Logs/AviatrixVPNC
org.pythonmac.unspecified.cura-lulzbot.cura-lulzbot	Cura LulzBot Edition	.cura|Library/Application Support/cura-lulzbot
org.r-project.r	R	.R|.Rapp.history|.RData|.Rhistory|.Rprofile|Library/R
org.racket-lang.drracket,org.racket-lang.drracketbc,org.racket-lang.gracket3m,org.racket-lang.prefs.rktd,org.racket-lang.slideshow,plt-autosave-toc-save.rktd,plt-autosave-toc.rktd	Racket	Library/Caches/Racket|Library/Racket
org.ren.rencal	renCal	Library/Application Support/rencal|Library/Caches/rencal|Library/Logs/org.ren.rencal
org.renpy.sdk	Ren'Py	Library/RenPy
org.sbarex.mediainfo.finder-extension	MediaInfoEx|MediaInfo	
org.sd.oscilloscope	Oscilloscope	
org.serviio.serviio-web-console	Serviio	Library/Application Support/Serviio-Console-Wrapper|Library/Caches/Serviio-Console-Wrapper
org.sparkle-project.downloader	Sparkle Test App|Sparkle	
org.speedcrunch.speedcrunch	SpeedCrunch	Library/Application Support/SpeedCrunch|Library/Caches/SpeedCrunch|Library/Preferences/SpeedCrunch
org.spyder-ide.spyder,org.spyder-ide.spyder-6	Spyder	.spyder-py3|Library/Application Support/Spyder|Library/Caches/Spyder
org.stablebar.app.sparkle	StableBar	Library/Application Support/StableBar|Library/Caches/StableBar
org.swi-prolog.swipl-win	SWI-Prolog	.config/swi-prolog
org.thaw.punkto.engine	Punkto	Library/Application Support/Punkto
org.thonny.thonny	Thonny	Library/Thonny
org.tordini.flavio.sofahelper	Sofa Server|Sofa	Library/Caches/Flavio Tordini/sofa-server
org.virtualbox.app.virtualbox	Oracle VirtualBox	Library/VirtualBox
org.weasis.launcher	Weasis	.weasis
org.wesnoth.wesnoth	The Battle for Wesnoth	
org.zotero.safariextensionapp.safariextension,org.zotero.zotero.safariextension,org.zotero.zotero.safariwebextension	Zotero	Library/Application Support/Zotero|Library/Caches/Zotero
org.zotero.zotero-beta.safariextension,org.zotero.zotero-beta.safariwebextension	Zotero|Zotero Beta	Library/Application Support/Zotero|Library/Caches/Zotero
p2p.kiwi	p2p.kiwi	Library/Application Support/bananas|Library/Logs/p2p.kiwi
pl.ads.simplysign-desktop,pl.unizeto.pcja.smartsign	SimplySign Desktop	
pl.maketheweb.pixelsnap	PixelSnap 2|PixelSnap	Library/Application Support/PixelSnap|Library/Caches/SentryCrash/PixelSnap*
pl.maketheweb.topnotch-launchatloginhelper	TopNotch	Library/Application Support/TopNotch
pl.wojciechkulik.snippety.revenuecat	Snippety	Library/Application Support/Snippety|Library/Logs/pl.wojciechkulik.Snippety.migration-logs-*|Library/Logs/snippety.txt
prc.excire.foto	Excire Foto	Library/Application Support/excire-foto
pro.betterdisplay.betterdisplay.controls,pro.betterdisplay.betterdisplay.osd	BetterDisplay	Library/Application Support/BetterDisplay|Library/Application Support/BetterDummy|Library/Caches/SentryCrash/BetterDisplay
qgroundcontrol.org	QGroundControl	
qisda.autolaunchddpmhelper,qisda.ddpm	DDPM	
qnap.com.qfinder	Qnap Qfinder Pro	Library/Application Support/QNAP|Library/Application Support/QNAP/QfinderPro|Library/Preferences/QNAP|Library/Preferences/QNAP/Qfinder.plist
qreader.marginstudy.easy,qreader.marginstudymac	MarginNote 5|MarginNote	
quiet.md	Quiet	Library/Application Support/quiet-md|Library/Caches/quiet-md|Library/Logs/quiet.md
raindrop.io	Raindrop.io	Library/Safari/Extensions/Raindrop.io.safariextz
readyapi-4.4.0	ReadyAPI-4.4.0|ReadyAPI Desktop	.readyapi
red.evelyn.accord	Accord|accord	
remove.bg-desktop	remove.bg	Library/Logs/remove.bg
replayweb.page	ReplayWeb.page	Library/Logs/ReplayWeb.page
research.shearwater.cloud,unity.shearwater-research.shearwater	Shearwater Cloud	
rs.ruffle.ruffle,rs.ruffle.ruffle.extension	Ruffle|ruffle	Library/Application Support/ruffle|Library/Caches/ruffle
ru.alexfreud.reamp.reampquicklook	Reamp|re:AMP	Library/Application Support/REAmp
ru.keyboop.app.sparkle	Keyboop	Library/Application Support/Keyboop|Library/Logs/Keyboop.log
ru.starmel.opensuperwhisper	OpenSuperWhisper	
sameerasw.airsync-mac.share,sameerasw.airsync-mac.widget	AirSync	Library/Application Support/airsync-mac
se.elektron.overbridgeengine	Overbridge	Library/Application Support/Elektron Overbridge|Library/Logs/Elektron Overbridge
se.oblador.hush,se.oblador.hush.contentblocker	Hush	
seb.glaciermac	Freeze	
self.kiwix	Kiwix	
sh.chef.chef-workstation	Chef Workstation	.chef-workstation
so.stencil.tern.tray	Tern	Library/Application Support/Tern|Library/Caches/Tern|Library/Logs/Tern
space.celestia.celestia	Celestia	
stream.yattee.app	Yattee	
switchcounts.txt	Switch|Switch Audio Converter	Library/Application Support/Switch|Library/Application Support/SwitchSubStatAbort
syride.sys-pc-tool	SYS PC Tool	.syride
szamowski.hora-direct.horawidgets,szamowski.hora-direct.revenuecat	hora Calendar	
tanin.tip	ProgrammableTooltip|Programmable Tooltip	
tech.dongdongbh.mindwtr.mindwtrwidgets	Mindwtr	Library/Application Support/mindwtr
tech.rocketman.choicespackager	Rocketman Choices Packager	
thumbnailbigcache.bin,thumbnailsmallcache.bin	StationTV Link|StationTV® Link	
tv.parsec.www	Parsec	.parsec
u.gg	U.GG|U GG	Library/Logs/U.GG
ui.wifiman-desktop	WiFiman Desktop	Library/Application Support/wifiman-desktop|Library/Logs/wifiman-desktop
uk.co.bzwrd.macperfmonitor	Mac Performance Monitor	Library/Application Support/MacPerformanceMonitor
uk.co.canimaansoftware.clamxav	ClamXAV	
uk.co.dssw.powermanager.update.download	Power Manager	
uk.co.echomist.preferencecleaner2	PreferenceCleaner 2|PreferenceCleaner	
uk.co.screamingfrog.seospider.ui.b	Screaming Frog SEO Spider	.ScreamingFrogSEOSpider
uk.co.screamingfrog.ui.b	Screaming Frog Log File Analyser	.ScreamingFrogLogfileAnalyser
uk.org.marginal.qlvideo.formatreader,uk.org.marginal.qlvideo.videodecoder	QuickLook Video	
uk.whatcable.whatcable.widget	WhatCable	Library/Application Support/WhatCable
ultrastardeluxe1.3	UltraStarDeluxe|UltraStar Deluxe	
unity.bricklink.patcher,unity.bricklink.studio	Studio	Library/Caches/com.plausiblelabs.crashreporter.data/unity.BrickLink.Studio
us.eidinger.swiftplantuml,us.eidinger.swiftplantumlsourceeditorextension	SwiftPlantUMLApp	
us.electronic.macdroid.aftfindersync,us.electronic.macdroid.mountprovider	MacDroid	Library/Application Support/FileProvider/us.electronic.macdroid.mountprovider|Library/Application Support/MacDroid|Library/Logs/MacDroid.log
us.zoom.airhost,us.zoom.caphost,us.zoom.transcode,us.zoom.xos.hotkey,us.zoom.zoomautoupdater	Zoom for IT Admins	.zoomus|Library/Application Support/CloudDocs/session/containers/iCloud.us.zoom.videomeetings|Library/Application Support/CloudDocs/session/containers/iCloud.us.zoom.videomeetings.plist|Library/Internet Plug-Ins/ZoomUsPlugIn.plugin|Library/Logs/zoom.us|Library/Logs/zoominstall.log|Library/Logs/ZoomPhone|Library/Preferences/ZoomChat.plist|Library/Safari/PerSiteZoomPreferences.plist|Library/SafariTechnologyPreview/PerSiteZoomPreferences.plist
us.zoom.xos,zoom.us	Zoom	.zoomus|Library/Application Support/CloudDocs/session/containers/iCloud.us.zoom.videomeetings|Library/Application Support/CloudDocs/session/containers/iCloud.us.zoom.videomeetings.plist|Library/Application Support/ZoomUpdater|Library/Internet Plug-Ins/ZoomUsPlugIn.plugin|Library/Logs/zoom.us|Library/Logs/zoominstall.log|Library/Logs/ZoomPhone|Library/Preferences/ZoomChat.plist
warsow-2.1	Warsow	
wiki.qaq.flow.flowdownwidget,wiki.qaq.flowdown.community	FlowDown	
wordpress.com	WordPress.com	Library/Application Support/Caches/wordpressdesktop-updater
world.cloudnet.client.cloudnetd	CloudNet|CloudNet for Mac client	
xyz.elemental	Elemental|elemental	
yandex.disk.2	Yandex.Disk.2|Yandex.Disk	
yandex.telemost	Yandex.Telemost|Yandex Telemost	
"""#
}
