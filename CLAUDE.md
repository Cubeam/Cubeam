# Cubeam

macOS uchun tozalash ilovasi (SwiftUI, Swift 6, SwiftPM, macOS 15+, faqat M chipli Mac: Intel va Windows haqida oʻylanmaydi, M1 asos). Interfeys oʻzbekcha, 2026-yil oktabrda qabul qilingan yangi alifboda: Ö Ğ Ş Ç, tutuq belgisi `ʼ`, "ng" oʻzgarmaydi. Fayl nomi, yoʻl, buyruq va `branch` kabi atamalar oʻz holicha. Ruscha va inglizcha tarjimasi bor: yangi matn `tr("…")` ichida va `Translations.swift` da uch tilda.
Nomi hamma joyda "Cubeam": ekranda, faylda (`Cubeam.app`), kodda, bundle id `uz.cubeam.app`. 0.23.0 gacha id boshqa edi: eski nom faqat koʻchirish uchun kerak joylarda turadi (`OldName`, `MoveInHelper`, bot; roʻyxati `docs/architecture.md`, "Nomi"), boshqa joyga yozilmaydi. Repo 2026-12-29 dan `github.com/Cubeam/Cubeam`. Eski `AlbatrosPromotions/Cubeam` ochiq turadi, oʻchirilmaydi va u hisobda na eski, na hozirgi nom bilan yangi repo ochilmaydi: 0.21.0 gacha nusxalar yangilanishni oʻsha yerdan oladi, keyingilari `cubeam.app/appcast.xml` dan (`docs/architecture.md`, "Yangilanish").
Tanishlarga tekin tarqatiladi. Asosiy koʻrinishi nur sochadigan kub, rangi bitta: moviy.

## Buyruqlar
- Test: `swift test` (faqat vaqtinchalik papkada ishlaydi)
- GitHubda: pull request tayyor boʻlganda testlar va tayyor yigʻma oʻzi yuradi, yashil boʻlgach qoʻshiladi (`docs/architecture.md`, "GitHubdagi sinov")
- Tayyor ilova: `scripts/build-app.sh` → `dist/Cubeam.app` (faqat M chip)
- Oʻrnatish oynasi: `scripts/make-dmg.sh` (`release.sh` oʻzi chaqiradi), surati `docs/dmg`
- Belgi: `Resources/Cubeam.iconset` va `Cubeam.icon` dan `scripts/make-icon.sh` yigʻadi
- Yangi versiya: `docs/releases/<versiya>.txt` (va `.ru.txt`, `.en.txt`) yoz, `scripts/release.sh <versiya>` (tayyorlaydi), `--publish` (hammaga chiqadi, avval foydalanuvchidan soʻra; qadamlari va keyin nima qaraladi: `docs/architecture.md`, "Yangi versiya chiqarish"). Yangiliklar qisqa: har biri bitta qator, hammasi yangilanish oynasiga surilmasdan sigʻadi (koʻpi bilan 8 ta). Muallifdan boshqa odam topgan kamchilik yoki bergan gʻoya qatorida qisqa faktdan keyin emoji va ismi bilan 2–3 soʻzli iliq hazil turadi (uch tilda, har tilda oʻzi kulgili, namuna `docs/releases/0.21.0.txt`): oldin ismi chiqishiga roziligi olinadi, hazil odam bilan birga, ustidan emas, notanish odamga yumshoqroq. Muallifning oʻz gʻoyasiga va maxfiylik qatorlariga hazil yozilmaydi
- Xavfsiz sinash: `scripts/make-sandbox.sh /yoʻl`, keyin `CUBEAM_SANDBOX=/yoʻl .build/debug/Cubeam`

## Qoidalar
- Oʻchirishni hech qachon haqiqiy fayllarda sinama. Faqat test yoki sandbox.
- Har bir oʻchirish `Remover` → `SafetyGuard` orqali oʻtadi. Uni chetlab oʻtadigan yoʻl qoʻshma.
- Sinov nusxasi foydalanuvchining ekranida oldinga chiqmasin va klaviaturani olmasin: debug yigʻma oʻzi orqada turadi (`StayBehind`), release yigʻmani ochishdan oldin soʻra. Tizim sozlamalari oynasini ochma.
- Commit, merge va pull requestda faqat odam turadi: muallif ham, hammuallif ham, javobgar ham u. Hech bir AI vositasi (Claude, ChatGPT, Codex, Gemini, Copilot va boshqasi) muallif yoki `Co-authored-by` boʻlmaydi, "Generated with…" va suhbat havolasi yozilmaydi. Commit buyurgan odamning git ismi bilan yoziladi, squash matni qoʻlda beriladi. Branch nomi `claude/`, `codex/` va shunga oʻxshash nom bilan boshlanmaydi, pull request faqat egasining Macʼidagi `gh` yoki brauzerdan ochiladi. `scripts/people-only.py` buzilganini rad etadi (`docs/architecture.md`, "Faqat odam turadi"); yangi klonda bir marta `scripts/people-only.py install`, yangi odam shu fayldagi `PEOPLE` ga qoʻshiladi.
- Shubha boʻlsa `.review`: element oldindan belgilanmaydi. `.safe` faqat qayta tiklanadigan yoki serverda bor narsa uchun.
- Bitta "Tozalaş": hammasi avval Savatga oʻtadi, oʻsha zahoti faqat oʻzi qayta yaratiladigan kesh butunlay oʻchadi (`Remover.eraseAtOnce` joyini va ichini oʻzi tekshiradi). Qancha butunlay, qancha Savatga ketishi tugma ustida bosishdan oldin yoziladi. Qolgani Savatda oʻz savolini kutadi, u yerdan faqat ilovaning oʻzi koʻchirgani oʻchiriladi. Qoʻlda belgilangan shubhali narsa doim Savatga boradi. Bitta istisno: ishi GitHubʼga yetgan worktree (`Remover.eraseFinished`, egasi sozlamada yoqqan boʻlsa), u 30 kun ichida qaytariladi.
- Yozuvlar ohangi: tizim xabari, qisqa va rasmiy. Avval nima boʻlgani yoki boʻlishi ("2 GB Savatga köçiriladi"), keyin nima kerakligi, koʻpi bilan ikki qisqa gap. Dastur "men" demaydi, "…sinmi?" deb soʻramaydi, maslahat va tasalli bermaydi. Sarlavha yoki tugma yetsa, izoh yozilmaydi.
- Kundalik boʻlimlarda "keş", "jurnal", "worktree" yozilmaydi: "vaqtinça fayl", "iş yozuvi", "loyiha nusxasi". Dasturçi boʻlimlarida keş mumkin.

## Xarita
- `Sources/CubeamCore`: skanerlar, git, xavfsizlik, oʻchirish (UI yoʻq)
- `Sources/Cubeam/AppModel.swift`: `Section` (ekranlar), menyu qatorlari, tekshirish va tozalash yoʻli
- `Sources/Cubeam`: oynalar. `Pieces.swift`: bir necha sahifada ishlatiladigan boʻlaklar. `ButtonRow.swift`: yonma-yon tugmalar, har doim teng oʻlchamda
- `Sources/Cubeam/Cube`: butun oyna bitta nurli kub atrofida. `CubePage`, `CubeRoom` qaysi sahifa va kub qayerda; `CubeFigures` raqamlar, `CubeBody` harakat, `CubeRenderer` chizish, `CubeHome` bosh sahifa; `Inside*` boʻlim ichi (sabablar `CubeamCore/Reasons.swift` da); `FlatListView` Ilovalar va Katta fayllar, ular darhol roʻyxat boʻlib ochiladi (`CubeamCore/FlatList.swift`); `DaysBody` disk tarixi ustunlari; `CubeWork` tozalash bosqichlari; `CubeTurn`, `CubeDawn` (`CubeamCore`) kubning burilishi va yorugʻligi. Kub ustidagi matnga `CubeInk`
- `Sources/Cubeam/Intro`, `CubeamCore/Intro`: kirish sahnasi, birinchi ochilishda bir marta (`Intro` qachon va qanday tugashi, `IntroShow` oynasi va soati, `IntroFilm` vaqtlari, `IntroRenderer` va `IntroShader` chizish)
- `Sources/Cubeam/Fonts.swift`: yozuv oʻlchamlari va kulranglar. Matnga `.font(.ui(.body))`, sarlavha va katta raqamga `.display(.large)` (`.font` ichida emas), kulrang matnga `.soft` (`.secondary` emas), bosiladigan soʻzga `.buttonStyle(.words)`; `.system` faqat SF Symbol uchun
- `Sources/Cubeam/MoveIn.swift`, `CubeamCore/OldHome.swift`, `Sources/MoveInHelper`: 0.23.0 va undan eski nusxaning sozlama, yozuv va kalitini olib oʻtish
- `Sources/CubeamCore/Language.swift`, `Translations.swift`: tillar. `Sources/Cubeam/LanguageChoice.swift`: qaysi tilda ochilishi
- `Sources/CubeamCore/OwnTraces.swift`, `Sources/Cubeam/SelfRemoval.swift`: Cubeam oʻzini Macʼdan oʻchirishi. Yangi joyga yozilsa, `OwnTraces.places` ga qoʻshiladi
- `Sources/Cubeam/SettingsView.swift`, `KeyWalk.swift`: sozlamalar oynasi, klaviatura bilan yurish
- `Sources/CubeamCore/SmartSearch.swift`: gapni tushunish va qidirish. `Sources/Cubeam/Search.swift`: qidiruv oynasi
- `Sources/CubeamCore/DiskMap.swift`, `DiskThings.swift`, `Sources/Cubeam/MapModel.swift`: disk xaritasi (oʻlchash, papkalarni nomi bilan atash, qavatlar)
- `Sources/CubeamCore/Snapshots.swift`: macOS nusxalari (snapshot) va Finder aytadigan boʻsh joy
- `Sources/CubeamCore/History`, `Sources/Cubeam/History`: disk tarixi (kim, qaysi kuni, qancha joy olgani; bashorat; kun ustunlari)
- `Sources/CubeamCore/CopyScanner.swift`, `Sources/Cubeam/Copies.swift`: bir xil fayllar (topish, oʻchirishdan oldingi tekshiruv, rasmli roʻyxat)
- `Sources/CubeamCore/Vitals`, `Sources/Cubeam/Bar`: menyu qatoridagi panel (oʻlchash, har soniyani yozib borish va orqaga qarash, sabab topish; `PanelMain` birinchi sahifa, `PanelSide` va `PanelNet` yonidagi sahifalar, `PanelFacts` nima deyilishi). `CubeamCore/QuickClean.swift`: paneldagi tozalash
- `Sources/CubeamCore/Networks`: har tarmoqda (kabel, Wi‑Fi, iPhone) kunlik trafik va vaqt, muddatsiz; menyu qatori fonda yozadi va koʻrsatadi, ruxsat soʻralmaydi
- `Sources/CubeamCore/Assistant`, `Sources/Cubeam/Assistant*.swift`: yordamchi. Avval oʻzi javob beradi (`Wish` savolni tushunadi, `RoomGoal` qancha joy va eng kam qarorni hisoblaydi, `Finding` raqamni topadi, `FindingWhose` papka kimniki ekanini `Origin/OriginBook` dan oladi, `AssistantWords` aytadi), bilmaganini va niyatni oʻylash kerak boʻlganini AIʼdan soʻraydi, sonlar doim oʻzida (soʻrov, nima yuborilishi, rejani tekshirish). Kalitsiz sinash: `scripts/pretend-ai.py`
- `Sources/CubeamCore/PileWatch.swift`, `Sources/Cubeam/Watch.swift`: worktreeʼlar haqida ogohlantirish
- `Sources/CubeamCore/Background`: macOS oʻzi ishga tushiradigan skriptlar va terminaldan ochiq qolgan dasturlar, panelning "Loyihalar" sahifasida (`BackgroundModel`, `PanelBackground`). Qoidalari `docs/architecture.md`, "Orqa fonda qolganlar"
- `Sources/CubeamCore/Finished`, `Sources/Cubeam/Finished`: ishi GitHubʼga yetgan worktreeʼlarni soʻrab yoki soʻramay oʻchirish (qoida, qaytarish, joy chegarasi, menyu qatoridagi savol, sozlama sahifasi)
- `Sources/CubeamCore/LeftBehind`, `Sources/Cubeam/LeftBehind`: Savatga tashlangan ilova qoldigʻini taklif qilish (payqash, shartlar, qaytarish; kichik oyna `Finished` niki)
- `Sources/CubeamCore/Origin`, `AppScanner.swift`: fayl qaysi ilovaniki, ilova oʻchsa nima ketadi, ketgan ilovalar qoldigʻi. `InnerData` ichki maʼlumot qatori, `AtlasText` ni `scripts/make-atlas.py` yasaydi (qoʻlda tahrirlanmaydi)
- `Sources/CubeamCore/ToolParts.swift`: dasturchi asbobining (SDK, til, kutubxona) ichki fayli, hech qayerda taklif qilinmaydi
- `Sources/CubeamCore/AgentScanner.swift`: AI agentlar qoldigʻi (kesh, suhbat, vaqtinchalik fayl, model)
- `Sources/CubeamCore/Freezer`, `Sources/Cubeam/Freezer`: muzlatgich (eski loyihani siqish, solishtirish, qaytarish; ayoz, muz kartalari)
- `Sources/CubeamCore/DeveloperScanner.swift`, `DeveloperTools.swift`: dasturchi axlati, simctl va docker bilan ishlash
- `Sources/CubeamCore/Music`, `Sources/Cubeam/Music.swift`: tozalash musiqasi (`MusicWalk` qaysi qism qachon, `MusicScore` soatga qoʻyish, `MusicMixer` ovozi, chalish, oʻchirish tugmasi)
- `Sources/CubeamCore/Feedback.swift`, `FeedbackPicture.swift`, `Sources/Cubeam/FeedbackSheet.swift`, `FeedbackPictures.swift`, `bot/`: fikr bildirish (xabar, rasm, oyna, Telegram bot, yopiq baza). Kelgan fikrlarni oʻqish: `node bot/read.mjs [kun]`
- `Sources/CubeamCore/Journal`, `Sources/Cubeam/Journal`: ishlar jurnali (nima oʻchgani va xatolar, 90 kun, faqat shu Macʼda; odam xohlasa fikr bilan yuboradi, nomlar yashiriladi)
- `Sources/CubeamCore/Share`, `Sources/Cubeam/Sharing.swift`, `share/`: anonim maʼlumot (rozilik, nima yuboriladi, kuniga bir marta yuborish; server va natijalar sahifasi)
- `Sources/Cubeam/Updates.swift`, `UpdatePage.swift`: yangilanish xabari va sahifasi (Sparkle). `CubeamCore/News`: yangiliklar matni va kub nima qilishi
- `docs/architecture.md`: xavfsizlik qoidalari va tuzoqlar. `docs/changelog.md`: tarix
