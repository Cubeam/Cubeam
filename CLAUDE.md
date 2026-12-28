# Cubeam

macOS uchun tozalash ilovasi (SwiftUI, Swift 6, SwiftPM, macOS 15+, faqat M chipli Mac: Intel va Windows haqida oʻylanmaydi, M1 asos). Interfeys oʻzbekcha, 2026-yil oktabrda qabul qilingan yangi alifboda: Ö Ğ Ş Ç, tutuq belgisi `ʼ`, "ng" oʻzgarmaydi. Fayl nomi, yoʻl, buyruq va `branch` kabi atamalar oʻz holicha. Ruscha va inglizcha tarjimasi bor: yangi matn `tr("…")` ichida va `Translations.swift` da uch tilda.
Nomi hamma tilda "Cubeam" (2026-12-26 gacha "Çinni"), fayl `Cubeam.app`. Ichki nomlar eskicha: bundle id `uz.chinni.app`, dastur, papka va turlar `Chinni`. Ularni oʻzgartirma: yangilanish, ruxsatlar va saqlangan sozlamalar shunga bogʻliq (`docs/architecture.md`, "Nomi"). Repo 2026-12-29 dan `github.com/Cubeam/Cubeam`. Eski `AlbatrosPromotions/Cubeam` ochiq turadi, oʻchirilmaydi va u hisobda `chinni` nomli repo ochilmaydi: 0.21.0 gacha nusxalar yangilanishni oʻsha yerdan oladi, keyingilari `cubeam.app/appcast.xml` dan (`docs/architecture.md`, "Yangilanish").
Tanishlarga tekin tarqatiladi. Asosiy koʻrinishi nur sochadigan kub, rangi bitta: moviy.

## Buyruqlar
- Test: `swift test` (faqat vaqtinchalik papkada ishlaydi)
- GitHubda: pull request tayyor boʻlganda testlar va tayyor yigʻma oʻzi yuradi, yashil boʻlgach qoʻshiladi (`docs/architecture.md`, "GitHubdagi sinov")
- Tayyor ilova: `scripts/build-app.sh` → `dist/Cubeam.app` (faqat M chip)
- Oʻrnatish oynasi: `scripts/make-dmg.sh` (`release.sh` oʻzi chaqiradi), surati `docs/dmg`
- Belgi: `Resources/Cubeam.iconset` va `Cubeam.icon` dan `scripts/make-icon.sh` yigʻadi
- Yangi versiya: `docs/releases/<versiya>.txt` (va `.ru.txt`, `.en.txt`) yoz, `scripts/release.sh <versiya>` (tayyorlaydi), `--publish` (hammaga chiqadi, avval foydalanuvchidan soʻra; qadamlari va keyin nima qaraladi: `docs/architecture.md`, "Yangi versiya chiqarish"). Yangiliklar qisqa: har biri bitta qator, hammasi yangilanish oynasiga surilmasdan sigʻadi (koʻpi bilan 8 ta). Muallifdan boshqa odam topgan kamchilik yoki bergan gʻoya qatorida qisqa faktdan keyin emoji va ismi bilan 2–3 soʻzli iliq hazil turadi (uch tilda, har tilda oʻzi kulgili, namuna `docs/releases/0.21.0.txt`): oldin ismi chiqishiga roziligi olinadi, hazil odam bilan birga, ustidan emas, notanish odamga yumshoqroq. Muallifning oʻz gʻoyasiga va maxfiylik qatorlariga hazil yozilmaydi
- Xavfsiz sinash: `scripts/make-sandbox.sh /yoʻl`, keyin `CHINNI_SANDBOX=/yoʻl .build/debug/Chinni`

## Qoidalar
- Oʻchirishni hech qachon haqiqiy fayllarda sinama. Faqat test yoki sandbox.
- Har bir oʻchirish `Remover` → `SafetyGuard` orqali oʻtadi. Uni chetlab oʻtadigan yoʻl qoʻshma.
- Sinov nusxasi foydalanuvchining ekranida oldinga chiqmasin va klaviaturani olmasin: debug yigʻma oʻzi orqada turadi (`StayBehind`), release yigʻmani ochishdan oldin soʻra. Tizim sozlamalari oynasini ochma.
- Commit, merge va pull requestda faqat odam turadi: muallif ham, hammuallif ham, javobgar ham u. Hech bir AI vositasi (Claude, ChatGPT, Codex, Gemini, Copilot va boshqasi) muallif yoki `Co-authored-by` boʻlmaydi, "Generated with…" va suhbat havolasi yozilmaydi. Commit buyurgan odamning git ismi bilan yoziladi, squash matni qoʻlda beriladi. Branch nomi `claude/`, `codex/` va shunga oʻxshash nom bilan boshlanmaydi, pull request faqat egasining Macʼidagi `gh` yoki brauzerdan ochiladi. `scripts/people-only.py` buzilganini rad etadi (`docs/architecture.md`, "Faqat odam turadi"); yangi klonda bir marta `scripts/people-only.py install`, yangi odam shu fayldagi `PEOPLE` ga qoʻshiladi.
- Shubha boʻlsa `.review`: element oldindan belgilanmaydi. `.safe` faqat qayta tiklanadigan yoki serverda bor narsa uchun.
- Avval Savat, keyin alohida tasdiq bilan faqat ilovaning oʻzi koʻchirgan narsalar oʻchiriladi. Ikkita istisno: yordamchidagi "N GB kerak" rejasi, unda bitta savol bilan faqat oʻzi qayta yaratiladigan kesh butunlay oʻchadi (`Remover.eraseAtOnce` joyini va ichini oʻzi tekshiradi), qolgani Savatda oʻz savolini kutadi; va ishi GitHubʼga yetgan worktree (`Remover.eraseFinished`, egasi sozlamada yoqqan boʻlsa), u 30 kun ichida qaytariladi.
- Yozuvlar ohangi: tizim xabari, qisqa va rasmiy. Avval nima boʻlgani yoki boʻlishi ("2 GB Savatga köçiriladi"), keyin nima kerakligi, koʻpi bilan ikki qisqa gap. Dastur "men" demaydi, "…sinmi?" deb soʻramaydi, maslahat va tasalli bermaydi. Sarlavha yoki tugma yetsa, izoh yozilmaydi.
- Kundalik boʻlimlarda "keş", "jurnal", "worktree" yozilmaydi: "vaqtinça fayl", "iş yozuvi", "loyiha nusxasi". Dasturçi boʻlimlarida keş mumkin.

## Xarita
- `Sources/ChinniCore`: skanerlar, git, xavfsizlik, oʻchirish (UI yoʻq)
- `Sources/Chinni/AppModel.swift`: `Section` (ekranlar), menyu qatorlari, tekshirish va tozalash yoʻli
- `Sources/Chinni`: oynalar. `Pieces.swift`: bir necha sahifada ishlatiladigan boʻlaklar. `ButtonRow.swift`: yonma-yon tugmalar, har doim teng oʻlchamda
- `Sources/Chinni/Cube`: butun oyna bitta nurli kub atrofida. `CubePage`, `CubeRoom` qaysi sahifa va kub qayerda; `CubeFigures` raqamlar, `CubeBody` harakat, `CubeRenderer` chizish, `CubeHome` bosh sahifa; `Inside*` boʻlim ichi (sabablar `ChinniCore/Reasons.swift` da); `FlatListView` Ilovalar va Katta fayllar, ular darhol roʻyxat boʻlib ochiladi (`ChinniCore/FlatList.swift`); `DaysBody` disk tarixi ustunlari; `CubeWork` tozalash bosqichlari; `CubeTurn`, `CubeDawn` (`ChinniCore`) kubning burilishi va yorugʻligi. Kub ustidagi matnga `CubeInk`
- `Sources/Chinni/Fonts.swift`: yozuv oʻlchamlari va kulranglar. Matnga `.font(.ui(.body))`, sarlavha va katta raqamga `.display(.large)` (`.font` ichida emas), kulrang matnga `.soft` (`.secondary` emas), bosiladigan soʻzga `.buttonStyle(.words)`; `.system` faqat SF Symbol uchun
- `Sources/ChinniCore/Language.swift`, `Translations.swift`: tillar. `Sources/Chinni/LanguageChoice.swift`: qaysi tilda ochilishi
- `Sources/Chinni/Welcome.swift`, `SettingsView.swift`, `KeyWalk.swift`: birinchi ochilish, sozlamalar oynasi, klaviatura bilan yurish
- `Sources/ChinniCore/SmartSearch.swift`: gapni tushunish va qidirish. `Sources/Chinni/Search.swift`: qidiruv oynasi
- `Sources/ChinniCore/DiskMap.swift`, `Sources/Chinni/MapModel.swift`: disk xaritasi (oʻlchash, qavatlar)
- `Sources/ChinniCore/Snapshots.swift`: macOS nusxalari (snapshot) va Finder aytadigan boʻsh joy
- `Sources/ChinniCore/History`, `Sources/Chinni/History`: disk tarixi (kim, qaysi kuni, qancha joy olgani; bashorat; kun ustunlari)
- `Sources/ChinniCore/CopyScanner.swift`, `Sources/Chinni/Copies.swift`: bir xil fayllar (topish, oʻchirishdan oldingi tekshiruv, rasmli roʻyxat)
- `Sources/ChinniCore/Vitals`, `Sources/Chinni/Bar`: menyu qatoridagi panel (oʻlchash, har soniyani yozib borish va orqaga qarash, sabab topish; `PanelMain` birinchi sahifa, `PanelSide` va `PanelNet` yonidagi sahifalar, `PanelFacts` nima deyilishi). `ChinniCore/QuickClean.swift`: paneldagi tozalash
- `Sources/ChinniCore/Networks`: har tarmoqda (kabel, Wi‑Fi, iPhone) kunlik trafik va vaqt, muddatsiz; menyu qatori fonda yozadi va koʻrsatadi, ruxsat soʻralmaydi
- `Sources/ChinniCore/Assistant`, `Sources/Chinni/Assistant*.swift`: yordamchi. Avval oʻzi javob beradi (`Wish` savolni tushunadi, `RoomGoal` qancha joy va eng kam qarorni hisoblaydi, `Finding` raqamni topadi, `FindingWhose` papka kimniki ekanini `Origin/OriginBook` dan oladi, `AssistantWords` aytadi), bilmaganini va niyatni oʻylash kerak boʻlganini AIʼdan soʻraydi, sonlar doim oʻzida (soʻrov, nima yuborilishi, rejani tekshirish). Kalitsiz sinash: `scripts/pretend-ai.py`
- `Sources/ChinniCore/PileWatch.swift`, `Sources/Chinni/Watch.swift`: worktreeʼlar haqida ogohlantirish
- `Sources/ChinniCore/Finished`, `Sources/Chinni/Finished`: ishi GitHubʼga yetgan worktreeʼlarni soʻrab yoki soʻramay oʻchirish (qoida, qaytarish, joy chegarasi, menyu qatoridagi savol, sozlama sahifasi)
- `Sources/ChinniCore/Origin`, `AppScanner.swift`: fayl qaysi ilovaniki, ilova oʻchsa nima ketadi, ketgan ilovalar qoldigʻi. `InnerData` ichki maʼlumot qatori, `AtlasText` ni `scripts/make-atlas.py` yasaydi (qoʻlda tahrirlanmaydi)
- `Sources/ChinniCore/ToolParts.swift`: dasturchi asbobining (SDK, til, kutubxona) ichki fayli, hech qayerda taklif qilinmaydi
- `Sources/ChinniCore/AgentScanner.swift`: AI agentlar qoldigʻi (kesh, suhbat, vaqtinchalik fayl, model)
- `Sources/ChinniCore/Freezer`, `Sources/Chinni/Freezer`: muzlatgich (eski loyihani siqish, solishtirish, qaytarish; ayoz, muz kartalari)
- `Sources/ChinniCore/DeveloperScanner.swift`, `DeveloperTools.swift`: dasturchi axlati, simctl va docker bilan ishlash
- `Sources/ChinniCore/Music`, `Sources/Chinni/Music.swift`: tozalash musiqasi (`MusicWalk` qaysi qism qachon, `MusicScore` soatga qoʻyish, `MusicMixer` ovozi, chalish, oʻchirish tugmasi)
- `Sources/ChinniCore/Feedback.swift`, `FeedbackPicture.swift`, `Sources/Chinni/FeedbackSheet.swift`, `FeedbackPictures.swift`, `bot/`: fikr bildirish (xabar, rasm, oyna, Telegram bot, yopiq baza). Kelgan fikrlarni oʻqish: `node bot/read.mjs [kun]`
- `Sources/ChinniCore/Share`, `Sources/Chinni/Sharing.swift`, `share/`: anonim maʼlumot (rozilik, nima yuboriladi, kuniga bir marta yuborish; server va natijalar sahifasi)
- `Sources/Chinni/Updates.swift`, `UpdatePage.swift`: yangilanish xabari va sahifasi (Sparkle). `ChinniCore/News`: yangiliklar matni va kub nima qilishi
- `docs/architecture.md`: xavfsizlik qoidalari va tuzoqlar. `docs/changelog.md`: tarix
