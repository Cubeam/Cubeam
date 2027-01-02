# Tarix

## Keyingi versiya
- Bosh sahifadagi tekshiruv jonli: topilgan narsa boʻlim tugashini kutmasdan darhol raqamga, kub nuriga va "Köriş" roʻyxatiga qoʻshiladi. Oldin raqam faqat butun boʻlim oʻqilgach oʻzgarardi.
- "Tozalaş" birinchi xavfsiz natija bilan yonadi, qolgan boʻlimlar orqada tekshirilaveradi. Oldin eng sekin boʻlim (odatda Ilovalar) kutilardi. Faqat bosish paytida raqamda turgan narsa tozalanadi, keyin topilgani natijadan soʻng koʻrinadi.
- Birinchi raqam ancha erta chiqadi: tez oʻqiladigan vaqtincha fayllar qolgan boʻlimlardan oldin tekshiriladi. Shu Macʼda 12 soniya oʻrniga 0,2 soniya.
- Tekshiruv tugamaguncha sarlavhada "Hozirça" deb turadi, ilovalar esa topilgani sayin sanaladi.
- Toʻxtatilgan tekshiruvda topilgani yoʻqolmaydi, sahifada "Tekşiruv yakunlanmagan" deb yoziladi.
- Ilova oʻchirilganda undan hech narsa jim qolmaydi. Faqat shu ilovaniki boʻlgan papka mayda va boʻsh fayllari bilan butun ketadi. Ichida odamning ishi boʻlishi mumkin boʻlgani alohida, belgilanmagan qatorda turadi: istasa, odam oʻzi belgilaydi va u ham faqat Savatga oʻtadi. Oldin bunday fayl faqat 10 MB dan oshsa aytilardi.
- Ilova oʻchgach, Cubeam uning joylarini yana bir marta koʻrib chiqadi va nechta fayl qolganini sababi bilan aytadi, hech narsa qolmagan boʻlsa, shuni aytadi.
- GIMP, Anki va DBeaver kabi ilovalarning papkasi endi taniladi. Firefox va Developer Edition birga turganda har biri oʻz profili bilan ketadi.

## 0.31.0 (2027-01-02)
- Cubeam birinchi marta ochilganda kirish sahnasi koʻrsatiladi: ekrandagi nurdan kub yigʻiladi va ilova oynasiga aylanadi. Istalgan tugma yoki bosish uni darhol tugatadi. Harakatni kamaytirish yoki VoiceOver yoqilgan boʻlsa, chiqmaydi, sekin Macʼda yengilroq chiziladi. Musiqaning avjida kubdan nur otiladi, oxiri esa bosh sahifa ustida oʻzi soʻnadi. Uni keyin Help menyusidagi "Cubeam bilan tanişiş" orqali, yangilaganlar esa bosh sahifadagi shu soʻz orqali koʻradi.
- Birinchi ochilishda alohida tanishtiruv sahifasi yoʻq: odam darhol bosh sahifani koʻradi, undagi gaplar kerak boʻlgan joyida aytiladi. Disk ruxsati birinchi tekshiruvdan keyin taklif qilinadi, AIʼga nima borishi kalit kiritiladigan sahifada ham yoziladi.
- Yangi odamda menyu qatoridagi panel birinchi tekshiruvdan keyin yonadi va bu bir marta, oʻchirish tugmasi bilan aytiladi. Oldin darhol yonardi. Cubeamʼdan foydalanib kelganlarga hech narsa oʻzgarmaydi.
- Sayt va README da oʻrnatishning uchinchi qadamidagi tugma nomi ilovadagidek: "Tekşiriş". Saytda panel birinchi tekshiruvdan keyin paydo boʻlishi yozilgan.
- Javob bermagan yordamchi dasturni (git, docker va boshqalar) kutish chegarasi endi doim ishlaydi. Oldin umumiy navbat kutayotgan ishlar bilan toʻlib qolsa, chegara ishlamas va jim qolgan Docker "konteyner yoʻq" deb tushunilishi mumkin edi.

## 0.30.0 (2027-01-01)
- Saytda AIʼga nima yuborilishi toʻliq yozildi: Mac sekinligi soʻralsa, protsessor, xotira, batareya holati va ishlab turgan dasturlar ham boradi. Oldin "faqat papka va ilovalar" deyilgan edi.
- Oʻchirilgan ilovaning ichidagi fondagi xizmat hali ishlab tursa, natija sahifasida ochiq aytiladi. Bunday xizmatni faqat ilovaning oʻzi oʻchira oladi, Cubeam uni toʻxtatmaydi. Oldin bu haqda hech narsa yozilmasdi.
- Yordamchi hozircha faqat Claude kaliti bilan ishlaydi. OpenAI va Gemini haqiqiy kalit bilan sinalmagani uchun berkitildi; oldin ulangan kaliti Macʼda qoladi, sahifada va sozlamalarda shu yoziladi va uni oʻchirsa boʻladi.
- Yordamchining Claude bilan ishlashi haqiqiy kalitda ikki marta sinaldi (157 javob), saytdagi "sinovda" belgisi olindi.
- AI javobidagi eski harflar ("uchun", "köçirish") yangi alifboga oʻtkaziladi. Nom, yoʻl va qoʻshtirnoq ichi oʻzgarmaydi.
- "Disk toʻldi" degan savolga AI oʻzidan "150 GB kerak" degan maqsad qoʻya olmaydi.
- "Uni keyin oʻchirsam boʻladimi" kabi savolda AIʼga suhbatda oxirgi marta nomi aytilgan narsa eslatiladi.
- Loyihaning yigʻma papkasida (`build`, Unityʼda `Library`) tayyor reliz yoki saqlangan fayl boʻlsa, qatorda shu yoziladi va yordamchi uni taklif qilmaydi. Savatga koʻchirishdan oldin ichiga yana qaraladi. Oldin papka faqat nomidan tanilardi va reliz u bilan birga, aytilmasdan ketishi mumkin edi.
- Yordamchi oxirgi 30 kunda ishlatilgan yigʻma papkani taklif qilmaydi.
- Yoʻl bilan soʻralgan papka ("mening_app/build oʻchirsam boʻladimi") aynan shu joydan topiladi. Oldin nomidagi "app" soʻzi tufayli begona ilova koʻrsatilishi mumkin edi.
- Yordamchi savolni notoʻgʻri tushunib, begona narsani koʻrsatmaydi. Oldin "tizim fayllarini oʻchirib joy och" degan savolga "tizim och" degan narsani qidirardi. Endi ishonchi komil boʻlmasa, savolni AIʼga beradi, kalit boʻlmasa, tushunmaganini ochiq aytadi.
- Yordamchi zaxira nusxani va uning ichidagi narsani hech qachon taklif qilmaydi, AI taklif qilsa ham rejaga kirmaydi.
- AIʼga papka papka deb aytiladi (oldin 51 GB papka "bitta fayl" deb borardi), "qotvotti" kabi soʻzlashuvdagi savolda Mac yuklamasi ham yuboriladi.
- Yordamchi disk oxirgi kunlarda qancha oʻsganini faqat savol shu haqda boʻlganda aytadi.
- "macOS yangilanmayapti, joy yoʻq deyapti" degan savol joy yetarli boʻlsa ham AIʼga boradi: demak, sabab joy emas.

## 0.29.0 (2026-12-31)
- Ilova Savatga tashlansa, bir daqiqadan keyin menyu qatori ostida kichik oyna chiqadi: undan qancha fayl qolgani va ularni ham Savatga koʻchirish tugmasi. Ichki maʼlumoti alohida, belgilanmagan qatorda, loyiha va hujjatlar joyida qoladi. Koʻchirilgani "Qaytariş" bilan qaytadi, ilovaning oʻzi Savatdan olinsa, fayllari ham oʻzi qaytadi.
- "Qoldiriş" shu ilova haqida boshqa soʻramaydi, "Boşqa taklif qilinmasin" taklifni butunlay oʻchiradi. Sozlamalarda qayta yoqiladi. Menyu qatori yoki toʻliq disk ruxsati boʻlmasa, oyna chiqmaydi.
- Oʻchirilgan ilovaning kirish yozuvlari endi belgilanmagan "Içki maʼlumoti" qatorida, kichik oynada ham, "Ilovalar" sahifasida ham. Oldin ular vaqtincha fayllar bilan birga ketardi va ilova qayta oʻrnatilsa, hisobga yangidan kirish kerak boʻlardi.
- Ilova bazasi va uning yonidagi fayllari (`-journal`, `-wal`, `-shm`) endi doim birga: birga ketadi yoki birga qoladi. Oldin baza joyida qolib, yonidagi fayli belgilangan qator bilan ketishi mumkin edi.
- Claudeʼning vaqtinchalik papkasida eslatma, skript yoki boshqa qoralama boʻlsa, u oʻzi belgilanmaydi, qatorda "Içida qoralamalar bor, körib çiqing" deb yoziladi. Oldin 3 kun tegilmagan papka ichida nima borligidan qatʼi nazar belgilanardi. Faqat surat, jurnal, yigʻma va yuklangan kutubxonadan iborat papka hozirgidek belgilanadi.
- Qoralamalar bor papkaning ichidagi yuklangan kutubxona va yigʻmalar alohida qatorda turadi va oʻzi belgilanadi: "Kutubxona va yiğma, qoralamalar qoladi". Suhbat 3 kun jim turgan boʻlsa, ular Savatga boradi, papkaning qolgani joyida qoladi.
- Tekshiruv paytida boshqa oynada ishlansa ham, tekshiruv sekinlashmaydi. Oldin oynasi oldinda turmagan Cubeamʼni macOS sekinlashtirardi va ilovalarni oʻqish 10 daqiqadan oshishi mumkin edi.
- Fayli juda koʻp ilova tezroq oʻqiladi: sinovda 48 soniya oʻrniga 12.
- Discord oʻchirilganda qoldigʻi ham butunlay ketadi. Oldin yuklab olingan dastur papkasidan 59 MB qolib ketardi.
- Ilova ketgan, lekin yordamchi dasturi qoldiqlar ichidan hali ishlab turgan boʻlsa, Cubeam avval uni odatdagidek yopadi (faqat aynan oʻsha joydan ishlayotganini), kichik oynada ham. Yopilmasa, sababi aytiladi. Oldin Figma qoldigʻi har safar "band" boʻlib joyida qolardi.
- Oʻchirilgan loyiha nusxasi qaytarilganda "saqlangan fayllari ham" faqat rostdan saqlangan fayl boʻlsa yoziladi.
- Cubeam oʻzini oʻchirgandan keyin boʻsh sozlama fayli ham qolmaydi.
- Ilova oʻchirilganda uning Mac bilan birga yonadigan fondagi xizmati ham oʻsha bitta parol bilan toʻxtaydi. Oldin Mullvad va WARP kabi VPN xizmati Mac qayta yoqilguncha ishlab turardi. Toʻxtamasa, natija sahifasida ochiq aytiladi.

## 0.28.0 (2026-12-31)
- Oyna uzoq qotib qolsa, jurnalga dasturning qayerida toʻxtagani ham yoziladi. Oldin Mac juda band boʻlganda joyi yozilmay qolardi va qatordan buni bilib boʻlmasdi. Joyi aniqlanmasa, bu ochiq aytiladi.
- Boʻlimga kirganda va bosh sahifaga qaytganda kub kamroq toʻxtab qoladi: yangi sahifa bir zumda emas, hali koʻrinmay turganida boʻlak-boʻlak yasaladi. Koʻrinishi va tezligi oʻzgarmadi.
- Ilovalarni tekshirish kamroq xotira oladi. Oldin oʻqilgan narsalarning vaqtincha maʼlumoti tekshiruv oxirigacha ushlab turilardi va dastur bir necha yuz megabaytga oʻsib ketardi. Topiladigan narsalar oʻzgarmadi.
- Savatdan qaytarilgan loyiha nusxasini git yana taniydi, natija sahifasi yopilgan va ilova qayta ochilgan boʻlsa ham. Oldin "Tayyor" bosilgandan keyin gitʼdagi yozuvi oʻchardi va papka oddiy papka boʻlib qaytardi. Nusxa Savatda turganda uning branchʼi ham, joyi ham boʻsh: yangisini ochish mumkin.
- Bir joydan ikki marta tozalangan narsa qaytariladi: yangisi joyiga keladi, eskisi Savatda qoladi. Oldin ikkalasi ham qaytmasdi.
- Bir qismi Savatdan oʻchirilgan narsaning qolgani qaytadi va nima yoʻqligi nomi bilan aytiladi. Oldin hech narsasi qaytmasdi.
- Kesh oʻchirilayotganda "Töxtatiş" darhol toʻxtatadi. Oldin katta papka oxirigacha oʻchardi: sekin diskda 12 soniya. Yarim qolgan kesh Savatda turadi, qancha oʻchgani va qancha qolgani aytiladi. Boshqa narsalar yarmida qoldirilmaydi.
- Keraksiz fayllar koʻp boʻlsa, tozalash ancha tez ketadi. Oldin har papkadan oldin Macʼdagi hamma ochiq fayl qayta sanalardi: sinov nusxasida 965 ta papka 100 soniya olardi, endi 1 252 tasi 3,7 soniya.
- Disk sekin ishlayotganda tozalash paytida oyna toʻxtab-toʻxtab qolmaydi: Savatga oʻtganlar roʻyxati endi fonda yoziladi.
- Finderʼda qulflangan fayl Savatga koʻchmasa, sababi aytiladi: "Qulflangan. Finderʼda qulfini oçiş kerak". Oldin "macOS ruxsat bermadi" deyilardi, vaholanki ruxsat bunga yordam bermaydi.
- Disk sahifasi keraksiz fayllar hali izlanmaganini aytadi: "Keraksiz fayllarni izlaş" tugmasi chiqadi, bosilsa, hajmlar shu sahifaning oʻzida koʻrinadi. Oldin har yangilanishdan keyin u joy birinchi tekshiruvgacha sababsiz boʻsh turardi.
- Bosh sahifadagi va Disk sahifasidagi boʻshaydigan joy bir xil sanaladi: faqat oldindan belgilanadigan narsalar. Ishi tugagan, lekin yaqinda ishlatilgan loyiha nusxasi "qölda tanlanadi" ga oʻtdi. Oldin Disk sahifasi uni ham qoʻshib, bir oz koʻproq aytardi. Nima oldindan belgilanishi oʻzgarmadi.
- Disk sahifasining roʻyxatida nomi bir xil ikki narsa koʻp joyda yotsa, qayerda ekani yoziladi: "Vaqtinça fayllar", "Application Support". Oldin ikkalasida "2 ta joyda" kabi yozuv turardi.
- VoiceOver bilan butun yoʻl eshitiladi: sahifa ochilganda uning nomi va sarlavhasi, xabarlar ("7 ta fayl joyiga qaytarildi"), qidiruv va yordamchi javobi, fikr yuborilgani yoki yuborilmagani, yangilanish bosqichlari oʻzi aytiladi. Oldin tugma bosilgach jim edi. Uzoq ishda har yarim daqiqada qayerga yetgani aytiladi.
- Belgilanmagan qator "Tanlanmagan" deb eshitiladi. Oldin tozalashdan oldin nima belgilanmaganini bilib boʻlmasdi.
- Menyu qatoridagi panelda VoiceOver avval kartalarni, keyin ochilgan sahifani oʻqiydi. Oldin ikkalasining qatorlari aralash kelardi.
- Yashirin roʻyxatlar va bezak rasmlar endi oʻqilmaydi, sozlamalarda bir nom ikki marta aytilmaydi.

## 0.27.0 (2026-12-31)
- Disk oʻlchanayotganda ham, qayta tekshirilganda ham orbita koʻrinadi: har papkaning kubi hajmi sanalgani sari oʻsadi, tugaganda soni qopqogʻiga yoziladi, oʻngdagi roʻyxat ham shu paytda toʻladi. Toʻliq disk ruxsati boʻlsa, chiziq diskning qancha qismi oʻqilganini koʻrsatadi. Oldin oʻlchash tugaguncha faqat bitta kub turardi.
- Disk oʻlchashning oxirida xarita tezroq chiqadi va sahifa qotib turmaydi: "Yakunlanmoqda" yoziladi, nur va chiziq tirik turadi. Kublar bir joydan boshqasiga sakramaydi.
- Disk sahifasida "Töxtatiş" oʻlchashni rostdan toʻxtatadi va oldingi xaritani oʻz holicha qaytaradi. Oldin oʻlchash fonda oxirigacha davom etardi.
- Diskning birinchi sahifasida kublar oʻrnini eslab qoladi: keyingi safar har papka oʻz joyida turadi.
- VoiceOver bilan ishlatish osonlashdi. Paneldagi tugma avval oʻz nomi va raqamini, keyin izohini aytadi: oldin izoh nomning oʻrniga chiqardi. Taqvimdagi kun, katakcha va yoqib-oʻchirgich ham nomi, holati bilan eshitiladi va bosiladi. Tekshirish yoki tozalash tugaganda natijasi oʻzi aytiladi, ↑↓ bilan yurilganda qaysi qatorga kelgani ham.
- Klaviaturaning Tab tugmasi bilan yurilganda kub sahifalarida ham qaysi tugmada turgani ramka bilan koʻrinadi. Oldin faqat boshqa oynalarda koʻrinardi.
- Roʻyxat qatorini VoiceOver qisqa aytadi: nomi, izohi, hajmi va belgilangani. Oldin har qatorda "Finderʼda körsatiş" ham oʻqilardi, endi u qatorning amali. Qidiruv va savol maydonlarining nomi bor, "Hammasini tanlaş" va guruh belgisi haqiqiy katakcha.
- Disk qachon toʻlishi haqida avval fakt aytiladi: "Oxirgi 5 kunda 20 GB joy egallandi". Taxmin faqat kamida 10 kunlik maʼlumot boʻlsa va bugun joy koʻpaymagan boʻlsa qoʻshiladi, yaxlit va shart bilan: "Şu surʼatda disk taxminan bir haftada töladi". Oldin besh kunlik band ishdan aniq kun chiqardi, u bir necha soatda ikki baravar oʻzgarib ketishi mumkin edi. Bosh sahifa, panel, disk tarixi, xabar va yordamchida bir xil.
- Jurnalga faqat shu Cubeamning toʻxtab qolgani yoziladi, oʻsha paytdagi versiyasi bilan. Oldin Macʼdagi boshqa nusxasining xatosi ham shu ilovaniki boʻlib chiqishi mumkin edi.
- Disk sahifasida aniq boʻshaydigan joy yonida oʻzingiz koʻrib tanlaydigani ham aytiladi: "7,6 GB qölda tanlanadi". Bosilsa, ular qayerdaligi va qaysi boʻlimda tanlanishi chiqadi. Oldin sahifa faqat birinchisini aytardi va katta "Vaqtinça fayllar" yonida kichik raqam tushunarsiz edi. Nima oʻchirilishi va nima oldindan belgilanishi oʻzgarmadi.
- Disk sahifasidagi vaqtinchalik fayllar orasida ilovaning keshi tanlansa, tugma "Ilovalar" boʻlimida oʻsha ilovaning qatorini ochadi. Oldin u yerdan yoʻl yoʻq edi.
- Disk sahifasidagi ikki tugma yonma-yon sigʻmasa, ustma-ust turadi. Oldin yozuvi kesilib qolardi.

## 0.26.0 (2026-12-30)
- Disk xaritasi oʻrnida yangi sahifa, "Disk orbitasi": ochiq papka oʻrtada koʻk kub, ichidagilari uning atrofida oʻz orbitasida. Hajmi qopqogʻiga yozilgan, nomi ostida turadi, kattasi oldinroqda. Bosilsa, papka oʻrtaga keladi. Mayda papkalar bitta kubda, "Yana 58 ta". Oldin yettitadan ortigʻi "Boşqa" boʻlib qolardi.
- Diskda qancha joy boʻshashi papkaning oʻzida koʻrinadi: nur oʻsha kubga boradi, ostida "26,2 GB böşaydi" yoziladi. Faqat boʻlimlar rostdan topgan bexatar narsalar sanaladi. "Yana 62,3 GB böşatiş mumkin" bosilsa, faqat shular qoladi, kub esa oʻz boʻlimiga olib boradi.
- Disk sahifasida oʻngda roʻyxat turadi: hammasi hajmi, ulushi va yoʻli bilan, qidiruv ⌘F.
- "macOS va boşqalar" kubi ham ochiladi: macOSʼning oʻzi, vaqtincha fayllar, Xcode simulyatorlari va xotiraga sigʻmagani alohida turadi. Vaqtincha fayllarni qaysi dastur qoldirgani koʻrinadi. Oldin bu kub nimaligi aytilmasdi, u esa koʻpincha diskdagi eng kattalardan biri.
- Nomi bir xil ikki papka, masalan ikkita "Library", kub ostida va roʻyxatda qayerda turgani bilan yoziladi.
- Menyu qatoridagi panelda boʻsh joy qolmaydi, kartalar oʻzi moslashadi. Qurilma ulanmagan boʻlsa, zaryad yonida batareya qancha vaqtga yetishi va chip harorati turadi. Xotirada boʻshatadigan narsa boʻlmasa, eng koʻp xotira olgan ilova koʻrinadi. Loyihasi yoʻq odamda Internet kartasida uni ishlatayotgan ilovalar chiqadi. Batareyasiz Macʼda harorat va ventilyator. Uch qurilma ulangan panel oldingidek.
- Paneldagi kartalarni oʻzingiz tanlaysiz: panel sozlamalari, "Kartalar". Keraksizi olib qoʻyiladi, yonidagisi uning oʻrniga yoyiladi, panel shunga qarab kichrayadi. Yangi karta "Savat" undagi fayllar hajmini koʻrsatadi. Olingan kartada muammo chiqsa, buni paneldagi gap aytadi.
- Bir necha ilova birga ishlatadigan papka ulardan biri Macʼda qolsa oʻchmaydi: Firefox va Firefox Developer Edition, Zed va Zed Preview, ikki xil Zen, Microsoft dasturlari. Oldin papka ichida ikkinchi ilovaning izi topilmasa, u birinchisi bilan ketishi mumkin edi.
- RunCat Neo, OpenRefine, Tabula, Snes9x kabi sakkizta ilovaning fayllari ilova Macʼda turganda ham "ketgan ilovaning qoldigʻi" boʻlib chiqishi mumkin edi: ichki nomining oxiri macOS qoʻshadigan belgilarga oʻxshaydi.
- Cubeam oʻrnatilishidan oldin oʻchirilgan ilovalar qoldigʻi koʻproq taniladi: bilgan ilovalari 3 623 tadan 4 328 taga yetdi. VS Code, Word, Excel, Zoom, Teams va Google Drive oldin roʻyxatda yoʻq edi.
- Telegram oʻchirilsa, boshqa dastur boʻlgan Telegram Desktopʼning papkasi unga yozilmaydi.
- Disk tarixi himoyalangan papkalarni (Savat, Mail, iCloud Drive) tashlab ketmaydi: macOS band boʻlib javob bermasa, papka oʻqish oxirida yana soʻraladi. Oldin bunday papka oʻsha kuni oʻqilmay qolardi. Baribir ochilmasa, farqi "Aniqlanmagan" qatoriga yoziladi, macOS nomiga emas.
- Faqat worktreeʼning oʻzida bor katta fayl haqidagi rozilik uning savol paytidagi ichiga tegishli. Savol ochiq turganda fayl oʻzgarsa, u oʻchmaydi va savol yangidan chiqadi. Oldin hajmi oʻsha qolsa, oʻzgargani sezilmas, fayl butunlay oʻchib ketardi.
- Kubdagi ilovalar doim oʻz rangida, har bir katak belgining fon rangiga toʻliq boʻyalgan, yonlari ham: Zoom koʻk, E-IMZO qora. Oldin sichqoncha kelguncha hammasi koʻk edi, ayrimlarini tanib boʻlmasdi.
- Sichqoncha kelgan ilova kub ichidan butun boʻlak boʻlib chiqadi. Oldin undan uzilib qolgandek koʻrinardi.
- Kubdagi ilova bosilsa, roʻyxat oʻsha ilovaning qatorida ochiladi va qator bir marta yonib oʻchadi. "Ilovalar" sahifasida yondagi kubda ham shunday. Oldin ilova roʻyxat boshiga chiqardi, lekin buni hech narsa bildirmasdi, yondagi kub esa bosh sahifaga qaytarardi.
- Yangi: "Işlar jurnali" (Sozlamalar, "Asosiy"). Nima, qayerdan, qachon oʻchirilgani, Savatga ketgani yoki butunlay oʻchgani, bajarilmagan boʻlsa sababi bilan. Cubeamning oʻz xatolari ham yoziladi: osilib qolgani, kutilmaganda yopilgani, tekshirishda ochilmagan papkalar, tozalashdan keyin joy qancha ochilgani. 90 kun faqat shu Macʼda turadi, "Tozalaş…" bilan istalgan payt oʻchadi.
- Fikr bildirishda jurnalni qoʻshib yuborsa boʻladi: oʻzi belgilanmaydi, ketadigan matn oldindan koʻrinadi, fayl, papka va loyiha nomlari raqam bilan almashtiriladi.
- "Cubeamʼni Macʼdan öçiriş" boshqa tozalash ketayotganda sababini aytadi: "Tozalaş tugaşi kutilmoqda". Kutish davomida ham shu yoziladi, tugamasa keyinroq urinish kerakligi chiqadi. Oldin tugma jim oʻchiq turar, sahifa 20 soniyagacha hech narsa demasdi.
- Savat oynasining sarlavhasi va guruhlari belgilangan fayllar hajmini koʻrsatadi. Oldin belgi olinsa ham jami hajm turardi.
- Paneldagi Savatning "Böşatiş" tugmasi tozalash natijasi ochiq turganda ham Savat oynasini ochadi. Oldin faqat bosh sahifa chiqardi.
- Chala qolib, keyingi ochilishda Savatga oʻtgan himoyalangan ilovalar ham Savat oynasida hajmi bilan turadi, oldingi versiya oʻtkazganlari ham. Oldin bosh sahifada ikki daqiqa aytilardi, keyin Cubeam ularni unutardi.
- Faqat Mac paroli bilan oʻchadigan narsa Savat oynasida alohida turadi: "Finderʼda öçiriş kerak", yonida "Savatni oçiş". Oldin belgilangan boʻlib chiqar, oʻchmagani keyin aytilardi.

## 0.25.1 (2026-12-29)
- "Yangilanişni tekşiriş" bosilganda yangi versiya boʻlmasa, "Eng yangi versiya örnatilgan" chiqadi va oʻzi yopilmaydi. Oldin javob bir soniyadan tez kelsa, sahifa xabarni koʻrsatmasdan yopilardi. Tekshirib boʻlmaganda sababi ham shunday yoʻqolardi.
- Tugma ilova ochilgan zahoti bosilsa ham javob keladi. Oldin fondagi tekshiruv ketayotgan boʻlsa, "Yangi versiya qidirilmoqda" qotib qolardi.
- Menyudagi "Yangi versiyani tekşiriş…" yopiq turgan bosh oynani ham ochadi.
- Disk tarixida har bir kunning yigʻindisi oʻsha kuni disk haqiqatda qancha oʻzgarganiga teng. Oldin faqat hamma kunlarning jami toʻgʻri edi, kunlarga boʻlinishi 2 GB gacha adashardi: sanasi yoʻq katta oʻzgarish butunicha bitta kunga yozilardi. Yangi oʻqishlardan boshlab ishlaydi, eski kunlar oʻzgarmaydi.
- Faqat boʻsh joydan bilingan oʻzgarish (masalan, ikki oʻqish orasida kelib ketgan fayl) alohida "Aniqlanmagan" qatorida turadi va macOS nomiga yozilmaydi.
- Himoyalangan ilova Savatga oxirigacha yetadi. Oldin macOS uning papkalarini berishga qoʻymasa, ilova vaqtincha papkada qolib ketardi: na joyida, na Savatda. Shunday qolganlari birinchi ochilishda Savatga oʻtadi va bosh sahifada aytiladi.
- Tasdiqlash oynasida belgisi olingan ilova yopilmaydi va vaqtincha fayllari ham qoladi.
- Bosh sahifadagi roʻyxat oynasidan faqat oynada koʻrsatilgani tozalanadi. Oldin roʻyxat ochiqligida panelda belgi oʻzgarsa, koʻrsatilmagani ham ketardi.
- "Oçiq qolgan" dasturlar orasida ostida Claude Code, Codex, Cursor yoki ochiq terminal turgani chiqmaydi: uni toʻxtatish ularni ham toʻxtatardi.
- Orqa fondagi skript darrov toʻxtamasa, macOS uni qaytadan ishga tushiradi. Oldin u kompyuter qayta yonguncha ishlamay qolardi.
- Panelda qaytarish bajarilmasa "1 tasi qaytarilmadi" emas, "Fayllar qaytarilmadi" chiqadi, orqa fondagi ish bajarilmaganda sababi yoziladi. Savat Finderʼda boʻshatilsa, Savat oynasi "0 KB" demay yopiladi.
- Savatdan oʻchmagan narsa administratorniki boʻlsa, uni Finderʼda oʻchirish kerakligi aytiladi.
- Tasdiqlash va Savat oynalarida ↑ ↓ va probel ishlaydi, ilovalar roʻyxatini VoiceOver bitta qator qilib oʻqiydi va belgilaydi.

## 0.25.0 (2026-12-29)
- Tozalash bitta bosishda tugaydi: qayta yaratiladigan vaqtincha fayllar darhol butunlay oʻchadi, qolgani Savatga koʻchadi. Qancha butunlay, qancha Savatga ketishi tugma ustida bosishdan oldin yoziladi, "Köriş" roʻyxatini belgilari bilan ochadi. Oldin besh marta bosish kerak edi.
- Savatdan oʻchirish alohida oynada: sabablari boʻyicha guruhlar, qoʻlda tanlangani birinchi turadi. Bir qismini qaytarib, qolganini oʻchirsa boʻladi.
- Natija sahifasida bitta tugma qoldi: "Tayyor".
- Roʻyxat ustida "Hammasini tanlaş" qatori, faqat bexatar narsalar uchun. Shubhalilari ostida "Qölda tanlanadi" bilan turadi. Oldin soʻz bosilganda baʼzi qatorlar oʻzi belgilanib qolardi.
- Menyu qatoridagi panelda tekshirish ham, tozalash ham oʻzida: asosiy oyna ochilmaydi. Nima topilgani boʻlim va sabab boʻyicha belgilari bilan koʻrinadi, tozalangani va joy qancha boʻshagani ham shu yerda. Oldin koʻk tugma roʻyxatini koʻrsatmasdan tozalardi.
- Panel va oyna Macʼni bir vaqtda oʻqimaydi, birining natijasi ikkinchisida ham chiqadi, belgilar ham.
- Disk xaritasi papkalarni emas, narsalarni nomi bilan koʻrsatadi: "Android NDK 28.2", "Docker", "Telegram". Ichida bitta papka bor papkalar oʻtkazib yuboriladi, bir dasturning turli joydagi papkalari qoʻshiladi ("2 ta joyda"). Oldin bitta narsaga yetguncha toʻqqiz martagacha bosish kerak boʻlardi.
- Diskda dasturning papkasi bosilsa, u kubdan oldinga chiqadi: hajmi, yoʻli, nima ekani, qayerda oʻchirilishi va "Finderʼda körsatiş". Cubeam tozalay oladigan joy uchun boʻlimga havola turadi.
- "Ilovalar" va "Katta fayllar" yonida butun kub emas, shu boʻlimning oʻz boʻlagi turadi, ikki barobar katta: belgilangan ilova va fayl darrov koʻrinadi.
- Bitta ham katta fayl boʻlmasa, boʻsh roʻyxat oʻrniga yopiq boʻlak va "Katta fayllar aniqlanmadi" turadi.
- Bosh sahifadagi kubning "Ilovalar" boʻlagida har katak bitta ilovani koʻrsatadi: bir oydan beri ochilmaganlari, eng eskisi birinchi, 18 tagacha. Belgilar kubning oʻz rangida, sichqoncha kelganda asl rangiga kiradi va ostida ilova nomi bilan qachon ochilgani yoziladi. Bosilsa, roʻyxat shu ilovadan boshlanadi. Oldin kataklar boʻsh turardi, balandligi hajmni bildirardi.
- Safari ichida ishlaydigan ilovalar (1Password for Safari, AdBlock) va oynasiz yordamchi dasturlar "Bir oy oçilmagan" deyilmaydi. Oldin har kuni ishlasa ham bir necha oydan beri keraksizdek koʻrinardi.
- Cubeam oʻzini Macʼdan oʻchira oladi: Sozlamalar, "Umumiy", "Cubeamʼni Macʼdan öçiriş". Oyna nima oʻchishini va nima qolishini oldindan aytadi, muzlatilgan loyihalar qoladi. Oldin ilova Savatga tashlansa, sozlamalari, disk tarixi va kaliti Macʼda qolardi.
- Birinchi ochilishda menyu qatoridagi panel haqida aytiladi va shu yerning oʻzida oʻchirib qoʻysa boʻladi. Oldin panel ogohlantirishsiz paydo boʻlardi.
- Birinchi ochilishdagi vaʼdalar aniq: "Vaqtinça fayllar butunlay öçiriladi", "Qolgan fayllar Savatga köçiriladi", "Fayllar mazmuni heç qayerga yuborilmaydi", AI ulansa unga nom, hajm va sanalar boradi.
- "Katta fayllar"da iPhone va iPad nusxalari chiqadi: har biri nomi, sanasi va hajmi bilan, qaysi biri eng yangisi yozilgan. Hech biri oʻzi belgilanmaydi, yordamchi ham taklif qilmaydi. Oldin ular faqat disk tarixida koʻrinardi.
- Tozalashdan keyin vaqtinchalik fayllar yana yigʻilishi aytiladi: "Şundan 3,1 GB vaqtinça fayl, ular keyinroq yana yiğiladi".
- Menyu qatoridagi "Loyihalar" sahifasida "Orqa fonda" yarmi: terminal yoki Claude Code ochib, ishlab qolgan dasturlar va macOS oʻzi ishga tushiradigan skriptlar, nomi, joyi va vaqti bilan. Xato bilan tugayotgani va skripti yoʻqolgani alohida turadi. Bir bosishda toʻxtaydi yoki olib tashlanadi va qaytariladi, skriptning oʻziga tegilmaydi.
- macOS oʻzi ishga tushiradigan skript turgan loyiha nusxasi tugagan deb hisoblanmaydi va taklif qilinmaydi, qatorida sababi yoziladi. Oldin u merge boʻlsa oʻchirilardi va macOS yoʻq skriptni ishga tushirishga urinaverardi.

## 0.24.1 (2026-12-29)
- 0.24.0 ga oʻtganda toʻliq disk ruxsati roʻyxatida "MoveIn" degan notanish qator chiqardi: bu Cubeamʼning eski identifikatoridagi qator, macOS uni ichki yordamchining nomi bilan koʻrsatgan. Endi yordamchi uni oʻzi olib tashlaydi, qolib ketsa, nomi "Cubeam (eski)".

## 0.24.0 (2026-12-29)
- Ilova macOS uchun ham Cubeam: identifikatori `uz.cubeam.app`, paketdagi dasturlar `Cubeam` va `CubeamMenu`, havolasi `cubeam://`. Eskisi faqat koʻchirish uchun qoladi (`docs/architecture.md`, "Nomi").
- Yangi nusxa birinchi ochilishida eskisining sozlamalari, disk tarixi, tarmoq hisobi, qaytariladigan loyiha nusxalari va yordamchi kalitini oʻzi olib oʻtadi, eski fon dasturlarini toʻxtatadi va kirishda ochilishni yangidan roʻyxatga oladi.
- Applications papkasida eski nomda qolgan fayl `Cubeam.app` ga oʻzi almashadi, yonida shunday fayl boʻlmasa.
- Toʻliq disk ruxsati, xabarlar va Bluetooth ruxsati bir marta qayta soʻraladi: macOS ularni identifikatorga bogʻlaydi.
- Ilova koʻchirilgan yoki nomi almashgan boʻlsa ham, yordamchi kaliti oʻchadi va almashadi. Oldin macOS buni jimgina rad etardi.
- Fikr `cubeam-fikr` manziliga ketadi, birinchi qatori `#cubeam`. Eski nusxalarning manzili ham ishlayveradi.

## 0.23.0 (2026-12-29)
- Hammasi serverda boʻlsa ham, merge boʻlmagan va pull request ochilmagan loyiha nusxasi oʻzi belgilanmaydi va "bexatar" deyilmaydi, qatorida sababi yoziladi. Oldin uch kun tegilmasa belgilanardi.
- Roʻyxatda ustun nomi yana bosilsa, tartib teskari boʻladi: kattasi yoki kichigi, eskisi yoki yangisi, nomi boshidan yoki oxiridan. Strelka qaysi tomonga ekanini koʻrsatadi. Muzlatgich va disk roʻyxatini ham ustun boʻyicha saralasa boʻladi, oldin ular faqat hajmi boʻyicha turardi.
- Qatordagi papka belgisi ustiga borilsa, toʻliq yoʻl chiqadi, hamma sahifada bir xil.
- "Katta fayllar": boʻsh saralash soʻzi koʻrsatilmaydi. Umuman hech narsa boʻlmasa, "Katta fayllar yöq" deyiladi, ustun nomlari va "Savatga" tugmasi turmaydi.
- "Keraksiz fayllar aniqlanmadi" ostida qolgan joyning sababi yoziladi: "462 MB qoladi. Içida iş maʼlumotlari bölişi mumkin". Oldin "jami 462 MB" deyilib, sarlavhaga zid koʻrinardi.
- AI agentlar roʻyxatidagi ogohlantirish qisqa va toʻliq koʻrinadi: "2 ta suhbat, qayta tiklab bölmaydi". Oldin aynan oxirgi, muhim soʻzi kesilib qolardi.
- Boʻlim ichidagi "Qolgani" ustuniga belgi qoʻyildi: bosilishi koʻrinib turadi.
- Disk sahifasida sichqon ostidagi boʻlakning nomi ajralib turadi, yuqoridagi katta raqam ham shu boʻlakniki boʻladi. Oldin u boʻsh joyni koʻrsatib turaverardi.
- Disk sahifasidagi Finder haqidagi gap tugallanmagan ishga oʻxshamaydi: "Finderʼda 96 GB körsatiladi: yana 18 GB joyni macOS kerak bölganda özi böşatadi".
- Trekpadda ikki barmoq bilan oʻngga surilsa, bir sahifa orqaga qaytiladi, brauzerdagi kabi. macOS sozlamasidagi "Swipe between pages" ga boʻysunadi.
- Sozlamalar, "Yordamçi": "Ulaş" yonida kalit olinadigan sahifaga havola, har provayder ostida toʻlov sharti, pastda haq provayderning oʻzida toʻlanishi yoziladi.
- Fikr oynasida "Texnik maʼlumot qöşilsin" belgisi nima yuborilishini nomi bilan aytadi, qatorlariga kub harakatining ravonligi qoʻshildi (`Feedback.notice` 4). Saytdagi "Maxfiylik siyosati" sahifasida shu ham yozilgan.

## 0.22.0 (2026-12-29)
- Repo `github.com/Cubeam/Cubeam` ga koʻchdi. Ilova yangilanishni `cubeam.app` dan soʻraydi, oldin GitHubdagi relizdan olardi. Eski nusxalar eski manzildan shu versiyaga oʻtadi.
- Yangilanish alohida oyna emas, bosh oynaning oʻz sahifasi. Har yangilik qatorida fakt, belgi va kim topgani turadi, kub har hazilni oʻzi oʻynab koʻrsatadi. Bu koʻrinishni foydalanuvchi keyingi yangilanishda koʻradi: sahifani eski versiya chizadi.
- Yuklash, tekshirish va oʻrnatish kub nurida koʻrinadi: yuklanganicha nur koʻtariladi, tekshirilayotganda kubdan oʻtadi, oʻrnatilayotganda kub yopilib aylanadi. Internet uzilsa, "Qayta uriniş" chiqadi, oldin sahifani yopib, boshidan boshlash kerak edi. Qayta ochilgandan keyin bir marta "Cubeam X örnatildi" yoziladi.
- Imzosi notoʻgʻri fayl kelsa, sababi aniq aytiladi: "Yuklangan fayl imzosi tasdiqlanmadi". Oldin umumiy "örnatilmadi" chiqardi.
- "Bu versiyani ötkazib yuboriş" olib tashlandi, "Keyinroq" yetadi.
- Yonma-yon tugmalar hamma sahifa va oynada bir xil oʻlchamda. Oldin asosiysi katta, yonidagisi kichik edi.
- Oyna ochilgandan keyingi birinchi soniyalarda kub ekranning toʻliq tezligida (120 kadr) chizilib, ortiqcha quvvat olardi. Endi boshidan 60 kadr.
- Fikr oynasida rasm qoʻshsa boʻladi, koʻpi bilan 3 ta: tashlab, ⌘V bilan qoʻyib yoki "Rasm qöşiş…" bilan tanlab. "Cubeam oynasini rasmga oliş" faqat Cubeam oynasini oladi, ruxsat soʻramaydi. Rasm yuborishdan oldin koʻrinadi, joylashuv kabi yashirin maʼlumot olib tashlanadi, matn bilan birga muallifning Telegramiga boradi. Rasm yetmay qolsa, matn baribir yetadi va rasmni qayta yuborsa boʻladi. Oldin rasm yuborish uchun Telegramga oʻtish kerak edi.
- Steam va Claude kabi ilovalar oʻz papkasi bilan ketadi. Oldin macOS sozlamasida papkaning nomi turgani uchun u "boshqaga kerak" deb hisoblanib, bir necha GB joyida qolardi.
- Ilova oʻchganda nima qolishi aytiladi: qatorida "2 GB qoladi", ochilganda va natija sahifasida sababi. Oldin buni hech narsa bildirmasdi.
- Chrome haqiqiy hajmi bilan turadi, macOS saqlaydigan nusxalari ham u bilan ketadi. Oldin 0 MB koʻrinardi.
- "Katta fayllar" loyiha va dasturlarning ichki fayllarini taklif qilmaydi. Loyihaning yigʻish papkasi bitta qator, sababi "Yiğiş natijalari".
- Gitʼga "eʼtibor berma" deyilgan fayl oʻzgargan boʻlsa, loyiha nusxasi endi "Hammasi serverda" deyilmaydi va belgilanmaydi.
- Vaqtincha papkada hisobga kirish maʼlumoti yoki saqlanmagan hujjat yotgan boʻlsa, u belgilanmaydi va sababi yoziladi.
- Uch kun jim turgan, lekin ochiq Claude suhbatining vaqtincha fayllari taklif qilinmaydi.
- Ishi tugamagan loyiha nusxasining `vendor` va `node_modules` kabi papkalari oʻzi belgilanmaydi va "bexatar" deyilmaydi. Qatorida ishi tugamagan nusxaga kerakligi va qaysi loyihaniki ekani yoziladi. Oldin nusxaga uch kun tegilmagan koʻrinsa belgilanardi, holbuki u yerdan sayt ishlab turgan boʻlishi mumkin.
- Loyiha nusxasi oxirgi marta qachon ishlatilgani ichidagi hamma fayldan bilinadi. Oldin faqat eng ustki papka va git yozuvi qaralardi, chuqurdagi ish koʻrinmasdi.
- Muzlatish yoki qaytarish yarmida toʻxtasa ("Toʻxtatish", joy yetmasligi, farq qilgan fayl), band qilingan xotira darhol boʻshaydi. Oldin har toʻxtashda 18 MB atrofida xotira va bir necha ip ilova yopilguncha qolardi.
- Tozalash yarmida uzilsa (Mac oʻchib qolsa), Savatga oʻtgan narsalar unutilmaydi: keyingi ochilishda bosh sahifada turadi.
- Bosh sahifadagi umumiy son "232 MB böşaydi" deb yoziladi. Oldin "keraksiz fayl" deyilgani uchun yonidagi "Keraksiz fayllar" boʻlimining oʻz soni bilan toʻgʻri kelmasdi. Yordamchida ham shunday.
- Yordamchidagi "N GB kerak" javobida gap ham, chiziq ham faqat belgilanganini sanaydi va belgi oʻzgarsa, birga oʻzgaradi. Oldin bitta sahifada ikki xil hisob turardi.
- Disk tarixi kunning jamini ham hisobga oladi: "Bugun 2,3 GB qöşildi, turli joylarga". Oldin hech kim yakka oʻzi 1 GB olmagan kuni "katta özgariş aniqlanmadi" deyilardi.
- Kub sichqonchaga ergashadi: bosib tortilsa, ozgina buriladi va qoʻyilganda joyiga qaytadi. Bosish avvalgidek boʻlimni ochadi.
- Boʻlimga kirganda va undan qaytganda kub qotib, keyin sakrab ketmaydi. Kub toʻxtab turadigan vaqt ikki baravar qisqardi, Katta fayllar va Ilovalarda ikki baravardan ham koʻp.
- Yopilgan fayl git ishga tushayotgan lahzada "band" deb chiqmaydi, disk tarixi ham oʻsha lahzada oʻqishni bekorga oʻtkazib yubormaydi.
- Oʻchirish yoki qaytarish oʻxshamasa, asl sababi aytiladi: diskda joy yetmadi, diskka yozish mumkin emas, bu diskda Savat yoʻq yoki xato raqami. Oldin hammasi "macOS ruxsat bermadi" deyilib, odam keraksiz joyga, ruxsat sozlamalariga yuborilardi.
- Tugagan worktreeʼlarni oʻchirish qismi rasmiy ohangda gapiradi. "Fikr" hamma sahifada bir joyda turadi, fikr oynasida bot uchun yoziladigan "#" belgisi koʻrinmaydi.
- Savat boʻsh boʻlsa, panel "Böş" deydi. Oldin Finderʼning xizmat faylini ham sanab, "549 KB" deb turar, Savat ochilsa ichida hech narsa koʻrinmasdi. Yordamchi ham Savatni savol berilgan paytda oʻlchaydi, oldin disk tarixidagi eskiroq raqamni aytardi.

## 0.21.0 (2026-12-28)
- Anonim maʼlumot yuborish: rozi boʻlgan odamning Cubeamʼi kuniga bir marta ommaviy ilovalar nomi, versiyasi va papkalarini, Macʼning umumiy holatini, topilgan va boʻshagan joyni yuboradi. Ism, fayl va loyiha nomlari ketmaydi. Nima ketishini oldindan koʻrsa, istalgan vaqtda Sozlamalarda toʻxtatsa boʻladi; yuborilgani saqlanib qoladi. Shart oʻzgarsa, yuborish toʻxtaydi va ruxsat qayta soʻraladi. Batafsili saytdagi yangi "Maxfiylik siyosati" sahifasida, oynada va Sozlamalarda unga havola bor.
- Muallif uchun natijalar sahifasi: atlasda yoʻq papkalar, ilovalar, boʻlimlar, oʻchmay qolganlarning sababi. Kirish Telegram botga `/natija` yozish bilan. Ilova va papka nomlari kamida uchta Macʼdan maʼlumot kelgach koʻrinadi.
- "Katta fayllar" Flutter va Android SDK kabi dasturchi asboblarining ichki fayllarini taklif qilmaydi. Oldin `flutter.jar` kabi fayllar roʻyxatda chiqar, oʻchirilsa Flutter ishlamay qolardi. Qidiruv, bir xil fayllar va oʻchirishdan oldingi tekshiruv ham shu qoidaga qaraydi.
- Tekshirish paytida nechta boʻlimdan nechtasi tugagani va oxirida qaysi biri qolgani yoziladi. Bitta boʻlimda va diskda harakatlanuvchi chiziq bor, diskda qancha oʻlchangani ham koʻrinadi.
- Har ichki sahifada "Boş sahifa" tugmasi va toʻliq yoʻl bor, disk xaritasida har papkaga bir bosishda qaytiladi. Oldin kichik "‹ Kub" turardi. "Umumiy" endi "Boş sahifa" deb ataladi.
- Tozalashdan keyin "Tayyor" bosilsa va boʻlimda hech narsa qolmagan boʻlsa, bosh sahifa ochiladi. Oldin boʻsh boʻlim ochiq qolardi.
- "Fikr" belgisi hamma sahifada koʻrinadi. Xabar yuborilayotganda tugmada aylanma belgi va "Yuborilmoqda" turadi.
- Fikr bildirish oynasida "Maxfiylik siyosati" havolasi bor: u yerda nima saqlanishi yozilgan (matn, xavfsizlik uchun yuborilgan vaqt va IP manzil). Oldingi versiyalardan yuborilgan fikrning IP manzili saqlanmaydi.
- Bot fikrlar nusxasini yopiq bazaga yozadi. Tahdid yoki haqorat kelsa, muallif shu xabarning yuboruvchisini ochib, dalil sifatida saqlashi va bloklashi mumkin. IP manzillar 90 kunda oʻchadi.

## 0.20.4 (2026-12-28)
- Paneldan tozalangan narsani toʻliq disk ruxsatisiz ham qaytarsa boʻladi. Oldin ruxsat boʻlmasa, "Qaytariş" umuman koʻrinmasdi.
- Savat Finderda boʻshatilgan boʻlsa, panel keyingi ochilishida buni biladi va "Joyni böşatiş" deb turavermaydi.
- "Joy kam qolganda ayt" yoki "söra" oʻchirilsa, shu kalit tufayli kutib turgan savol ham yopiladi.
- Til yoki dasturchi boʻlimlari sozlamada oʻzgarsa, menyu qatori buni darhol biladi. Oldin panel ochilguncha eski tilda qolardi.
- "Mac yonganda işga tuşiriş" kaliti tizim sozlamalarida oʻchirilgan yoki yoqilganini koʻrsatadi. Sozlamalar oynasi tizim sozlamalaridan qaytilganda ruxsatlarni ham yangidan oʻqiydi.
- Uyqu rejimini bloklayotgan dastur oʻz belgisi bilan koʻrinadi. Oldin bir necha Claude Code suhbati ochiq boʻlsa, oʻrniga oy belgisi chiqardi.
- Birinchi ochilish sahifasida toʻliq disk ruxsati berilgach, qatori "Berilgan" deb turadi. Oldin qator jimgina yoʻqolardi.
- Kichik oyna (fikr bildirish, yangilanish, tasdiq) ochiq turganda ham ilovadan chiqsa boʻladi. Oldin ⌘Q ishlamas, Macʼni oʻchirish ham shu sabab toʻxtab qolardi.
- Muzlatgichda bir nechta loyiha belgilansa, "aniqlandi" soni kamayib qolmaydi. Bosh sahifada boʻlim ustiga borilganda "Tekşiruv ötkazilmagan" emas, qachon tekshirilgani yoziladi.

## 0.20.3 (2026-12-28)
- Quvvat olayotgan har bir qurilma yashil chaqmoq va yashil chiziq bilan ajralib turadi: Mac, har bir quloqchin, quloqchin qutisi, sichqoncha, klaviatura. Birinchi sahifada ham, Qurilmalar sahifasida ham bir xil. Qutisida yotgan, Macʼdan uzilgan AirPods ham koʻrinadi.
- Panel ochiq turganda qurilma ulangani, uzilgani, foizi va quvvat olayotgani 2 soniyada oʻzi yangilanadi (oldin 20 soniyada). AirPods quloqqa taqilganda tugma bosish shart emas.
- Qurilma allaqachon ulangan boʻlsa, uning tugmasi Bluetooth ruxsatini soʻramaydi.

## 0.20.2 (2026-12-28)
- Disk tarixi ishonchli boʻldi. Kunlik oʻqish uzilib qolsa, boshidan emas, kelgan joyidan davom etadi: band Macʼda kunlar endi tushib qolmaydi.
- Loyiha nusxasi oʻchirilganda asl papka "oʻsdi" deb koʻrinmaydi, oldingi kunlardagi shunday sonlar ham tuzaladi. Haftalik oʻsish endi faqat oʻlchangan kunlardan olinadi va diskdagi haqiqiy oʻzgarishga teng: koʻpaygani undan katta boʻlsa, nima ketgani ham yoziladi.
- Vaqtincha fayllar oʻz qatorida koʻrinadi, oldin "macOS va boshqalar" ichida edi.
- Paneldagi uyqu rejimini oʻchirish ("1 soat", "4 soat", "Doim") ekranni ham yoniq ushlaydi. Oldin Mac uxlamas, lekin ekran macOS sozlamasidagi vaqtda oʻchib, qulflanardi.
- Bu tanlov yangilanish va qayta ochilishdan keyin saqlanadi, "1 soat" va "4 soat" boshlangan vaqtidan davom etadi.

## 0.20.1 (2026-12-28)
- Menyu qatoridagi panel Macʼning tepa qoshi va menyu qatori tagiga kirib ketmaydi: ikkala oyna ham ulardan 6 nuqta pastda ochiladi. Zaryad eslatmasi va tugagan loyihalar haqidagi savol ham shunday. Ekran paneldan past boʻlsa, panel biroz kichrayib toʻliq koʻrinadi.

## 0.20.0 (2026-12-28)
- Menyu qatoridagi panel butunlay yangi: hamma asosiy raqam birinchi sahifada, blok bosilsa yonida oʻz sahifasi ochiladi. Kichik kub paneldan ketdi, belgilar Appleʼniki, dasturlar oʻz belgisi bilan. Asosiy oyna va menyudagi belgi oʻzgarmadi.
- Diskni panelning oʻzida tozalasa boʻladi: birinchi bosish Savatga koʻchiradi, ikkinchisi alohida savol bilan joyni boʻshatadi. Faqat xavfsiz deb topilgani kiradi, qolgani asosiy oynada.
- Internet sahifasida trafik kunlar va oylar boʻyicha, har tarmoqda alohida, qaysi dastur qancha ishlatgani bilan. Tezlik birinchi sahifadan oʻlchanadi, manzillar bitta bosishda nusxa olinadi.
- Internet uzilsa, sababi aytiladi: ulanish, router yoki provayder. VPN yoqilgan boʻlsa aybdor aytilmaydi.
- AirPodsʼning chap, oʻng va gʻilof quvvati alohida, qurilmani paneldan ulash va uzish mumkin (ruxsat birinchi bosilganda soʻraladi). Quvvati tugayotgan qurilma haqida bir marta eslatiladi. Zaryadlagich kuchsiz boʻlsa, necha vatt kelib, necha vatt ketayotgani koʻrinadi.
- Raqamlar titramaydi: mayda oʻzgarish koʻrsatilmaydi, kattasi darhol chiqadi. Ventilyator aylansa, tezligi yoziladi.
- Mac qotsa, qizisa yoki diskda joy qolmasa, tepada bitta gap aytadi va bosilsa oʻsha paytni yoki oʻsha blokni ochadi. Bajarilmagan ish (yopilmagan ilova, toʻxtamagan server, band disk, ulanmagan Wi‑Fi) oʻz qatorida aytiladi, majburlash alohida savol bilan.
- Tozalashda bir qismi qolsa, nechta fayl va nima uchun qolgani yoziladi. Ikki ventilyatorli Macʼda ikkalasining tezligi koʻrinadi.
- Panel sozlamalari qayta chizildi: belgi yonidagi sonni jonli koʻrinishidan tanlasa boʻladi, uyqu rejimi 1 soat, 4 soat yoki doimga oʻchiriladi.
- Tugagan loyihalar haqidagi savol panel koʻrinishiga oʻtdi, tozalash paytida nechanchisi ketayotgani koʻrinadi.
- "Loyihalar" sahifasida bir necha server ishlayotgan loyihada endi har biri alohida toʻxtatiladi, porti koʻrinadi va bosilsa brauzerda oʻsha manzil ochiladi. "Disk" sahifasiga disk xaritasiga havola qaytdi.
- Panel yopiq turganda sarfi ikki baravar kamaydi, ochiq turganda ham eskisidan kam.

## 0.19.0 (2026-12-28)
- Tozalash musiqasi yangilandi: tozalashning oʻzi uchun yozilgan qismlardan tuziladi. Avj endi yarmida uzilmaydi: koʻtarilish boshlansa, choʻqqisiga yetadi va kamida toʻrt takt yangraydi, yorugʻ yakun joy rostdan ochilgach keladi. Oldin musiqa ish qachon tugashini taxmin qilar, xato boʻlsa avj oʻrniga jimlik yoki boshqa qism eshitilardi.
- "Musiqani eşitiş" oʻzgarmadi, eski tugal asarni chaladi.
- Ilova 1,5 MB ga kattalashdi (`Cubeam-asar.m4a` 3,1 MB, eski `Cubeam-yol.m4a` olib tashlandi).
- Tugagan worktreeʼlarni oʻchirish toʻliq tekshirildi (44 xil uydirma worktree, haqiqiy git bilan) va xavfsizroq boʻldi. Endi bular ham joyida qoladi: Jupyter natijasi kabi, git filtri commitga qoʻymagan qismi bor fayl; branchsiz qilinib, tashlab ketilgan commit; submoduleʼda faqat teg bilan saqlangan commit; loyihaning oʻzida turib worktreeʼda ishlayotgan Claude yoki Codex; muharrirda ochiq yoki Docker ishlatayotgan papka; draft PR; asosiy branchi `develop` boʻlgan loyihada endi ochilgan worktree.
- "Merge bölganini söramay öçir" endi yoqilishidan oldin yigʻilganlarini ham oladi. Oldin "Keyinroq" bosilsa yoki "söra" ham belgilansa, ular abadiy qolib ketardi (0.18.0 da shunday qoldirilganlari qoladi, ularni roʻyxatdan tozalasa boʻladi).
- Birinchi marta yoqqanda chiqadigan roʻyxat javobsiz yopilsa, keyingi safar yana chiqadi.
- GitHub javob bermagan loyihalar (GitLab, boshqa hisob) nomi bilan aytiladi. Oldin "Ulangan" deb turar, lekin ularda hech qachon soʻramasdi.
- Yangi loyihalar toʻliq disk ruxsatisiz ham topiladi, submodule qaytarilganda toʻladi, Codex worktreeʼlari loyiha nomi bilan emas, branchi bilan ataladi.
- "Ilovalar" va "Katta fayllar" endi birdaniga toʻliq roʻyxat boʻlib ochiladi, oldin avval toʻrtta kub chiqardi. Sabablar roʻyxat ustidagi tugmalarda: "Bir oy oçilmagan", "Ekran va Zoom yozuvlari". Kichik kub chapda turadi, bosilsa bosh sahifaga qaytaradi. Boshqa boʻlimlar oʻzgarmadi.
- Oʻchirilgan ilovalardan qolgan narsa "Ilovalar" tepasida bitta qatorda, ochilsa har ilova alohida belgilanadi. Savatga koʻchirilgandan keyin ham roʻyxat joyida qoladi.
- Qolgan boʻlimlarning yozuvlari ham qayta yozildi (worktree oynalaridan tashqari): boʻlim ichi, qidiruv, nusxalar, disk tarixi, menyu qatori, yordamchi, muzlatgich, yangilanish va fikr bildirish. Yordamchi ham "men" demaydi; AIʼga beriladigan yoʻriqnoma ham shu ohangga oʻtdi.
- Yordamchining sarlavhasi hali belgilanmagan joyni vaʼda qilmaydi: "65 GB böş joy qiliş mumkin".
- Menyu qatori har bir tarmoqdagi trafik va vaqtni kunma-kun yozib boradi: kabel, har bir Wi‑Fi, har bir iPhone. Hozircha faqat hisob, koʻrinishi yangi panel bilan chiqadi. Maʼlumot shu Macʼdan chiqmaydi, joylashuv ruxsati soʻralmaydi.

## 0.18.0 (2026-12-28)
- Tugagan worktreeʼlarni oʻchirish (Sozlamalar → Worktree, odatda oʻchiq). AI agent ochgan worktreeʼning ishi GitHubʼga yetib borsa, Cubeam uni oʻchirib joy ochadi. Uch xil: joy kam qolganda aytadi, PR yuborilishi bilan menyu qatoridan soʻraydi, merge boʻlganini soʻramay oʻchiradi. Har birini alohida belgilasa boʻladi.
- Saqlanmagan ishi bor yoki agent ichida ishlayotgan worktreeʼga tegilmaydi. `.env` kabi fayllar 30 kun saqlanadi va "Qaytariş" worktreeʼni oʻz joyida yana ochadi. Faqat shu yerda bor katta fayl boʻlsa, alohida soʻraydi.
- Ochiq ilovani ham oʻchirsa boʻladi: qulf va "avval yoping" yoʻq. "Hozir oçiq" yozuvi ilova yopilishi bilan oʻzi yoʻqoladi. Oldin Cubeam buni tekshiruv paytida yozib qoʻyar, ilova yopilgach ham qulf turaverardi.
- Oʻchirishda ochiq ilovani Cubeam oʻzi yopadi, tasdiqlash oynasi buni oldindan aytadi. Ilova saqlash haqida soʻrasa, javob kutiladi. Majburlab yopilmaydi: yopilmagan ilova joyida qoladi va qayta urinsa boʻladi.
- Boshqa boʻlimlarda ham ilova yopilishini kutayotgan qator endi oʻzi ochiladi, qayta tekshirish shart emas.
- Kub sahifasida bitta katta narsa oʻchayotganda ham son va chiziq yurib turadi.
- Birinchi ochilish, asosiy oyna, tozalash va sozlamalar yozuvlari qayta yozildi: qisqa va rasmiy, ortiqcha tushuntirishsiz. "Öçirilsinmi?" oʻrniga nima boʻlishi aytiladi, qaytarib boʻlmaydigan oʻchirish oldidagi ogohlantirish joyida qoldi.
- Musiqa endi faqat tozalashda chalinadi, qolgan paytda Cubeam jim. "Tozalaş" bosilganda boshlanadi, haqiqiy foizga ergashadi va joy rostdan ochilganda choʻqqiga chiqadi. Joy ochilmasa yoki toʻxtatilsa, gʻalabasiz soʻnadi. Savat keyin boʻshatilsa, choʻqqi oʻshanda chalinadi. Qisqa ishda asar qisqaradi, uzunida orasida jimlik bor. Oldin tinch sahifada ham aylanib turardi va tozalashga bogʻlanmagan edi.
- Sozlamalar → Asosiy → "Musiqani eşitiş": butun asarni boshidan oxirigacha chaladi.
- Ilova 1,6 MB ga kattalashdi (ulanish joylarining aks-sadolari, `Cubeam-yol.m4a`).

## 0.17.0 (2026-12-28)
- Tozalagandan keyin joy toʻliq boʻshamasa, sababi aytiladi: "8 GB ni macOS nusxasi uşlab turibdi, keyin özi böşaydi". Faqat har fayl boʻyicha isbotlangani yoziladi, katta son esa rostdan ochilgan joy.
- Disk sahifasida macOS nusxalari (snapshot) alohida koʻrinadi: nechta va eng yangisi qachon. Hajmi yozilmaydi, chunki macOS uni ilovalarga aytmaydi. Cubeam ularni oʻchirmaydi.
- Finder bilan farq bitta qatorda: "Finder 96 GB deydi, 18 GB ini macOS hali böşatmagan".
- Ilova bilan birga uning himoyalangan qismlari ham ketadi: Mac yonganda oʻzi ishga tushadigan xizmat, yordamchi dastur, yangilovchi (Zoom, AnyDesk, VPN kabilar). "Himoyalangan qismlari" alohida qator, belgisini olib tashlasa boʻladi. Parolni macOS bir marta soʻraydi, bu oldindan aytiladi, Cubeam uni koʻrmaydi. Parol berilmasa, ular joyida qoladi va qayta urinsa boʻladi.
- Himoyalangan ilovaning oʻzi ham (Zoom, AnyDesk, App Store ilovalari) endi oʻchadi. Oldin Cubeam parol oynasi chiqadi deb kutardi, lekin macOS uni hech qachon ochmagan va "ruxsat bermadi" deyilardi.

## 0.16.0 (2026-12-27)
- Yordamchining katta yozuvi rostini aytadi: reja maqsadga yetmasa, "75 GB böş qilamiz" emas, "Hozirça 16 GB çiqadi, 60 GB emas" deyiladi. Oldin AIʼdan soʻralganda sarlavha maqsadni, ostidagi chiziq esa haqiqatni aytardi.
- Ilova bilan birga uning ichki maʼlumoti ham ketadi: yozishmalar tarixi, brauzer profili, kirish yozuvlari, oʻz bazasi. U "Ilovalar"da alohida qator, belgisini olib tashlasa boʻladi, faqat Savatga tushadi. Loyiha, hujjat va videolar avvalgidek joyida qoladi. Ilova allaqachon ketgan boʻlsa, qator oʻzi belgilanmaydi.
- Savatga oddiy tashlab oʻchirilgan ilovaning qoldigʻi endi topiladi: Cubeam ilovani turganida eslab qoladi va ochiq roʻyxatdan (Homebrew, 3 600 ilova) nomini taniydi. Oldin papkasi ichki nomi bilan atalmagan ilovaning (Notion, Discord, Signal) deyarli hammasi egasiz qolardi.
- Qoladigan ilova begona papkaga qoʻygan faylga tegilmaydi (Bitwardenʼning Brave papkasidagi fayli).
- Boʻsh qolgan papkalar ham yigʻishtiriladi.

## 0.15.0 (2026-12-27)
- Yordamchi soʻzni emas, niyatni tushunadi. "50 GB kerak" desa, shu joy ishlatilgandan keyin Macʼning oʻziga ham joy qolishini hisoblaydi: 50 GB sizga, 15 GB Macʼning oʻziga (katta diskda koʻproq). Buni ikki boʻlakli chiziq koʻrsatadi, har belgi bilan toʻladi.
- Yuzlab qator oʻrniga eng kam qaror: xavfsizlari bitta qatorda, yetmasa bitta-ikkita katta narsa, masalan oylab ochilmagan arxiv, sababi bilan. Oldin roʻyxatga faqat "keraksiz" deb topilganlari kirardi, 50 GB lik eski arxiv esa koʻrinmasdi. Oldindan belgilanmaydi.
- Joyni nima yeyayotganini soʻralmasdan aytadi: "Joyni eng köp «Xcode» olyapti", oxirgi 7 kunda qancha.
- AI kaliti bor odamda joy va reja haqidagi savolni endi AI oʻylaydi: 3 soatlik 4K video, yangi oʻyin yoki macOS yangilanishi aslida qancha joy olishini biladi, keyingi gapga qarab rejani oʻzgartiradi. Hamma raqam, belgi va oʻchirish xavfsizligi Cubeamʼning oʻz hisobida qoladi. AI javob bermasa, Cubeam oʻzi javob beradi.
- "Keyingi savollarda söramay yubor": yuborishdan oldingi sahifa har safar chiqmaydi. Odatda oʻchiq.
- "yana 20 GB" desa, oldingi savolga qoʻshib hisoblaydi.

## 0.14.0 (2026-12-27)
- Yordamchi "Bu papka nimaniki, oʻchirsam boʻladimi?" ga aniq javob beradi: qaysi ilovaniki, buni nima isbotlaydi va oʻchirsa boʻladimi. AIʼsiz, tekin. Yoʻlini yozsa, papkani oynaga tashlasa yoki tanlab bersa boʻladi. Isbot boʻlmasa, shuni ochiq aytadi.
- "50 GB kerak" endi oxirigacha bajariladi: reja, bitta savol, tozalash, keyin rostdan qancha joy ochilgani va yetgan-yetmagani. Bitta savol bilan faqat ilovalar oʻzi qayta yaratadigan kesh butunlay oʻchadi; ichidan kirish yozuvi yoki hujjat chiqqani va qolgan hamma narsa Savatda oʻz savolini kutadi.
- Ochiq ilovaning vaqtincha fayllari rejaga qoʻshilmaydi: u turganda joy baribir ochilmaydi. Yetmay qolsa, qaysi ilovani yopsa yana qancha chiqishi aytiladi.

## 0.13.2 (2026-12-27)
- "Ilovalar"da ilovaning oʻzi qolsa, undan faqat chinakam vaqtincha fayl va ish yozuvini alohida oʻchirsa boʻladi. 0.13.0 va 0.13.1 da "Vaqtinça fayllar" qatoriga saytlarga kirish yozuvlari (Cookies) va dastur holati ham tushib qolgan edi: Chrome, VS Code yoki Postman turganda shu qator oʻchirilsa, odam akkauntlaridan chiqib ketishi mumkin edi.
- Kirish yozuvlari, holat, sozlama va ilovaning oʻz qismlari endi faqat ilova bilan birga oʻchadi: ilova belgilanmaguncha ularni belgilab boʻlmaydi, yonida "faqat ilova bilan" deb yozilgan.

## 0.13.1 (2026-12-27)
- Ketgan dastur endi oʻz jurnalidan ham taniladi: papkaning oʻzi qaysi ilova ichidan ishlaganini yozib qoʻygan boʻlsa va u ilova yoʻq boʻlsa, qoldigʻi "Öçirilgan ilovalardan qolgan"da chiqadi. Oldin ichki nomi hech qayerda qolmagan dasturning papkasi egasiz hisoblanardi (Windsurfʼning yangi nomi Devin, Cursor).
- Brauzerga asoslangan dastur qoldigʻini tozalaganda oxirgi ikki-uch mayda fayl joyida qolib ketmaydi (Diaʼda 2 ta, 8 KB).

## 0.13.0 (2026-12-27)
- Ilova oʻchirilganda uning butun diskdagi izlari topiladi: nomi boʻyicha emas, dalil boʻyicha (kim yozgani, imzosi, vaqti, nimani tilga olgani). Oldin faqat ichki nomi bilan boshlangan papkalar topilardi.
- Faqat oʻzi qaytib keladigan narsa ketadi: vaqtincha fayl, ish yozuvi, sozlama, ilovaning oʻz qismi. Siz yaratgan narsa va nimaligi isbotlanmagan fayl joyida qoladi. Roʻyxatda faqat oʻchadigan narsa koʻrinadi.
- Kimniki ekani aniq aytilmagan joy oʻchmaydi: ilova bilan bir vaqtda paydo boʻlgani yoki nomi oʻxshagani yetmaydi.
- Applications papkasidan Savatga sudrab oʻchirilgan ilovalarning qoldigʻi "Ilovalar"da alohida guruh: "Öçirilgan ilovalardan qolgan". Oldindan belgilanmaydi.
- Boshqa ilovaga ham kerak boʻlishi mumkin boʻlgan papka hech qachon taklif qilinmaydi.
- Biror dastur yoki xizmat hali yozayotgan jurnal va vaqtincha fayl oldindan belgilanmaydi va Savatga olinmaydi. Oldin faqat ochiq ilovaning nomi tekshirilardi, oynasi yoʻq xizmatning jurnali esa Savatda ham oʻsib borardi va Savat boʻshatilganda joy boʻshamasdi.

## 0.12.0 (2026-12-27)
- Yordamchi koʻp savolga endi oʻzi javob beradi: kalitsiz, tekin, bir zumda va shu Macʼning haqiqiy raqamlari bilan. "Mac nega sekin?", "Joy qayerga ketdi?", "50 GB joy kerak", "Buni oʻchirsam boʻladimi?", batareya, qizish, ilovalar, bir xil fayllar. Javob yonida bosiladigan bitta tugma. Oldin har savol uchun kalit va AI kerak edi.
- Aniq bilmasa, "Aniq ayta olmayman" yoki "Buni özim bilmayman" deydi va AIʼdan soʻrashni taklif qiladi.
- AIʼga savolga tegishli qisqa maʼlumot ketadi, odatdagi model Sonnet 5.6 (tanlagichdan almashtirsa boʻladi). Bir savol taxminan 1 sent, oldin 3–5 sent edi. Javoblari ham qisqa: avval javob, keyin sababi.
- Cubeam oʻrnatish oynasining oʻzidan ochilsa, uni Applicationsʼga koʻchirish kerakligini aytadi va oʻsha oynani ochib beradi. Allaqachon oʻrnatilgan boʻlsa, oʻrnatilganini ochadi. Oldin tepadagi belgi chiqmasdi va sababi aytilmasdi.
- Fikr boti ham endi Cubeam: Telegramdagi nomi, rasmi, tavsifi va yozuvlari uch tilda. Manzili oʻsha, eski versiyalardan yozilgan fikrlar ham keladi.
- macOS papkaga ruxsat soʻraganda sababi oddiy tilda: "Katta fayllarni topiş uçun. Sizdan söramay heç narsa öçirilmaydi." Oldin "worktree" soʻzi bor edi.
- Toʻliq disk ruxsati berilmagan Macʼda tozalangan "Keraksiz fayllar" va boʻsh "Ilovalar" ichida qulf va "Körişga ruxsat yöq" chiqmaydi: u papkalar ruxsatsiz ham oʻqiladi, demak "Toza". Bu yozuv faqat hech narsa topilmagan katta fayllarda qoladi.
- Tozalangan joy boʻsh joyga nisbatan kichik boʻlsa, "102 GB edi, endi 102 GB" deyilmaydi, faqat hozirgi boʻsh joy yoziladi.
- Ruscha matnlar aniqroq: "Программы" papkasi, "Весь список", "3 объекта нельзя будет вернуть", "Запускать вместе с Mac", "Записи о работе".

## 0.11.2 (2026-12-27)
- Internet tezligi oʻlchanayotganda qaysi yoʻnalish ketayotgani bir qarashda koʻrinadi: avval yuklab olish, keyin joʻnatish oʻlchanadi. Tepada strelka va jonli raqam, kubda oʻlchanayotgan boʻlak yorugʻ, navbatdagisi yopiq, tugaganida belgi va natijasi. Oldin ikkalasi birga oʻlchanib, tepadagi raqam qaysinikiligi yozilmasdi.
- macOS 15 da internet tezligini oʻlchash vositasiga u yerda yoʻq bayroq berilmaydi: notanish bayroq bilan vosita oʻlchamay chiqib ketadi.

## 0.11.1 (2026-12-26)
- Bir narsa ikki boʻlimda belgilangan boʻlsa, "Umumiy"da bir marta sanaladi va bir marta soʻraladi. Oldin jami koʻproq chiqardi, tozalashdan keyin esa "Qolgan 1 ta narsa joyida turibdi" deyilardi.
- Ilova oʻchirilgach, uning koʻrinmay qolgan qoldiqlari belgilangan holda turib qolmaydi.
- Roʻyxat tuzilgandan keyin ochilgan ilovaning vaqtincha fayllariga tegilmaydi. Biror dastur yozayotgan yoki yurgizayotgan katta fayl ham joyida qoladi.
- JetBrains va Android Studioʼning kod oʻzgarishlari tarixi (Local History) va Poetry kutubxonalari oldindan belgilanmaydi.
- Cubeam oʻz fayllarini tozalashga taklif qilmaydi. Boshqa nomi ham bor katta fayl chiqmaydi: uni oʻchirish joy boʻshatmaydi.
- "Böşadi" faqat macOS joyni rostdan sanaganda yoziladi. Hali sanamagan boʻlsa, shuni aytadi.
- "Bugun" va "kecha" kalendar kuni boʻyicha: kechqurun koʻrilgan roʻyxat ertalab "bugun" boʻlib turmaydi.
- Yordamchidan "yana 20 GB boʻshat" deb soʻralsa, maqsad hozirgi boʻsh joyga qoʻshiladi.
- Disk tarixining kunlik oʻqishi juda band Macʼda ulgurmasa, har yarim soatda emas, 6 soatdan keyin qayta urinadi.

## 0.11.0 (2026-12-26)
- Cubeamʼning oʻz musiqasi bor. Tinch paytda sokin qismi, tekshirishda koʻtariluvchi, tozalashda kuchli qismi chalinadi, joy rostdan boʻshaganda yorugʻ oxiri. Bosh sahifadagi karnay belgisi yoki Sozlamalardan oʻchiriladi, balandligi ham oʻsha yerda.
- Faqat Cubeam oldinda turganda chalinadi. Boshqa dasturda ovoz boʻlsa yoki qoʻngʻiroq ketayotgan boʻlsa, kutib turadi.
- Menyu qatoridagi panel qotmaydi. Kub, Wi‑Fi, ilova belgilari va xotira sahifasidagi roʻyxat endi asosiy oqimni kuttirmaydi. Sahifadan sahifaga oʻtgandagi eng uzun kutish 54 ms edi, 31 ms boʻldi.
- Wi‑Fiʼni qayta ulash avval soʻraydi, chunki bir necha soniya internet uziladi. Oldin katak bosilishi bilan uzilardi.
- "Cubeamʼni ochish" kichraytirilgan oynani ham qaytaradi. Ilova ochilmasa, panel shuni aytadi.
- Yangilangan Macʼda ham ilova nomi "Cubeam": Finder va ilovalar roʻyxatida eski nom chiqmaydi.
- Xotira sahifasidagi bekor ilovalar har qarashda oʻrnini almashtirmaydi, grafikdagi soniyalar siljimaydi.
- Har dastur yonida oʻz belgisi: Claude Code endi terminal emas. Simulator, Instruments va DeviceHub "Xcode" deb, Steam terminal deb koʻrinmaydi, Claude ilovasi bilan Claude Code alohida qatorda. Ilovasi yoʻq vositalar (PHP, Node, baza, Docker) nima ekanini bildiradigan belgi oldi. Mac koʻrinishi almashsa yoki ilova yangilansa, belgi ham yangilanadi.
- Panelda Cubeamʼning oʻzi ham "Cubeam" deb yoziladi, faylning nomi eski boʻlsa ham.
- Qidiruvga juda katta son yozilsa ("99999999999 GB dan katta"), ilova yopilib ketmaydi.
- Xcode 27 da Simulator oʻrniga kelgan DeviceHub ham taniladi: u ochiq turganda simulyator keshiga tegilmaydi, panelda loyiha ishi sifatida koʻrinadi.
- Savatdan oʻchirish koʻp mayda faylli papkada taxminan ikki baravar tez: ish M chipning toʻrt yadrosiga boʻlinadi, quvvat 20 % ga koʻproq ketadi.
- Toʻliq disk ruxsati kutilayotganda ilova har 2 soniyada emas, borgan sari kamroq tekshiradi.
- Birinchi marta oʻrnatish uchun `Cubeam.dmg`: ikki marta bosilsa, bezatilgan oyna ochiladi va Cubeam Applications ustiga sudraladi. Yangilanish avvalgidek.

## 0.10.0 (2026-12-26)
- Ilovaning yangi nomi: Cubeam. Belgisi ham yangi, qorongʻi va shaffof koʻrinishi bor. Sozlamalar, ruxsatlar va yozuvlar joyida qoladi, yangilanish odatdagidek keladi.
- Yangilangan Macʼda faylning eski nomi qoladi. Ilovani yopib, uni `Cubeam.app` deb nomlasa boʻladi.
- "Laganim" sahifasi va uni ulashish olib tashlandi. Tanishtiruv sahifasida lagan oʻrnida kub turadi.
- Yangi muzlatgich papkasi "Cubeam Muzlatgich". Eski nomdagi papka bor boʻlsa, oʻsha ishlatilaveradi, ichidagi loyihalarga tegilmaydi.
- "Umumiy" endi nur sochadigan kub: yetti boʻlagi yetti boʻlim, kubning oʻzi menyu. Har boʻlakdagi nur shu boʻlimda belgilangan joyni koʻrsatadi, diskdagi koʻk toʻlgan qismini. Tozalashda nur fayllar Savatga oʻtgan sari oʻchadi, disk ostidagi nur esa joy rostdan boʻshaguncha turadi. Yorugʻ va qorongʻi koʻrinishda.
- Har boʻlim ham kub: boʻlakni bossangiz, u oldinga chiqib sabablarga boʻlinadi (tugagan ishlar, eski versiyalar, vaqtincha fayllar…). Sababni belgilasa yoki ichini ochib koʻrsa boʻladi. Diskda papkalar qavat-qavat turadi, muzlatgichda muzdagi loyihalar oldinda.
- Disk tarixi, qidiruv va AI yordamchi ham kub atrofida. Tarixda har kun bitta ustun: balandligi oʻsha kuni qancha joy olingani, ostidagi muz boʻlagi oʻchirilgani, toʻq sariq ustun disk toʻladigan kun.
- Qidiruvda va yordamchining rejasida kubning faqat topilgan narsa yotgan boʻlaklari yonadi. Yordamchi oʻylayotganda nimani koʻrayotgani ham kubda.
- Yordamchida nechta qator yuborilishi sarlavhaning oʻzida yozilgan, maqsadga (masalan 50 GB) qancha qolgani kub ostida.
- Menyu qatoridagi panel yangi: bitta gap, bitta kub, bitta tugma. Gap hozir eng muhimini aytadi: kim Macʼni band qildi, nega qotdi, qaysi ilovalar bekor xotira egallab turibdi. Kub boʻlagini bossangiz, oʻsha qismi ochiladi, "Hammasi" ostida vaqt chizigʻi, dasturlar va hamma raqamlar.
- Panel bekor turgan ilovalarni bir bosishda yopadi. Nima yopilishi oldin koʻrinadi, saqlanmagan ishi bor, ovoz chiqarayotgan yoki oldinda turgan ilovaga tegilmaydi.
- Internet sahifasida tashqi IP, router va DNS bor, bosilsa nusxalanadi. Tashqi IP faqat shu sahifa ochilganda ipify.org dan soʻraladi. Wi‑Fiʼni shu yerdan qayta ulasa boʻladi.
- Paneldagi kartalarni yashirish va tartiblash olib tashlandi: kartalar yoʻq, kub boʻlaklarining oʻrnini almashtirsa boʻladi.
- Menyu qatoridagi belgi ham kub: muammo boʻlsa boʻlaklari ajraladi.
- Roʻyxatlarni uch xil boʻlib koʻrsa boʻladi: sababi, turi, eskiligi. Har roʻyxatning oʻz qidiruvi bor.
- "Katta fayllar"da ikkita yangi guruh: ekran va Zoom yozuvlari, oʻrnatuvchi fayllar. Hech biri oʻzi belgilanmaydi.
- Bir sabab ostida bir necha joydan kelgan narsalar ham hajmi boʻyicha turadi.
- Boʻsh joy hamma sahifada bitta: Disk sahifasi ham, bosh oyna ham shu daqiqadagini koʻrsatadi. Oldin Disk sahifasi disk oʻqilgan paytdagisini aytardi.
- Belgilanmagan narsa qolgan boʻlsa, "Hammasi toza" demaydi: qancha borligini va oʻzingiz tanlashingizni aytadi.
- Sozlamalarda koʻrinish: Mac kabi, yorugʻ yoki qorongʻi. Uchta kichik oynadan tanlanadi, asosiy oyna, sozlamalar va menyu qatoridagi panel darrov oʻzgaradi. Tanlanmasa, avvalgidek Mac koʻrinishiga ergashadi.
- Oʻchiq turgan tugmalar kulrang va oʻqiladi. Oldin yorugʻ koʻrinishda oqish koʻk ustidagi oq yozuv koʻrinmasdi.
- Qidiruv, yordamchi savoli va kalit maydonidagi namuna yozuv toʻqroq. Disk xaritasi roʻyxatida "macOS va boshqalar" qirqilmaydi.
- Sayt va GitHub sahifasi ham Cubeam: ilovadagi nurli kub brauzerda jonli chiziladi, boʻlaklarini bossa boʻladi. Oʻzbekcha, ruscha, inglizcha.

## 0.9.1 (2026-12-25)
- Disk xaritasi va disk tarixidan boʻlimga oʻtganda siz koʻrgan papka roʻyxatning tepasida turadi. U yerda tozalanadigan narsa boʻlmasa, shuni aytadi.
- Qidiruvda Esc yozganingizni darhol oʻchirib yubormaydi: birinchi marta belgilaydi, ikkinchisida tozalaydi. Roʻyxatdan Esc bilan matnga qaytiladi.
- Qidiruvdagi belgi boʻlimdagi belgi bilan bitta: birida qoʻysangiz, ikkinchisida ham turadi.
- "Katta" soʻzi qidiruvda ham 100 MB dan boshlanadi, "Katta fayllar" boʻlimidagidek. Oldin 500 MB edi va boʻlimda bor fayl qidiruvda chiqmasdi. "Ulkan" 500 MB, ilovalarda "katta" ham 500 MB.
- Yordamchining yon menyuda oʻz qatori bor. ⌘1, ⌘2… endi "Umumiy"dan boshlanadi, qidiruv ⌘F, yordamchi ⌘K.
- Menyuda "Oynani yopish" (⌘W) va "Tozalash…" (⌘⏎) bor.
- Muzlatgich ish tugamasdan "Muzladi" demaydi, oxirigacha "Yakunlanmoqda" turadi.
- Yangilanish oynasida "Bu versiya kerak emas" oʻrniga "Bu versiyani oʻtkazib yuborish", ostida nima boʻlishi yozilgan.
- Roʻyxatlarni saralasa boʻladi: kattasi, eskisi, nomi, katta fayllarda turi boʻyicha ham (video, arxiv, oʻrnatish fayllari). Tanlov har boʻlimda esda qoladi.
- Finderʼda koʻrsatish, "Shunisi qolsin" va disk tarixidagi boʻlimga oʻtish tugmalari doim koʻrinadi, kursor kutmaydi. Finder belgisi endi papka. Qatorda oʻng tugma menyusi bor: belgilash, ochmasdan koʻrish, Finderʼda koʻrsatish, yoʻlini nusxalash.
- Katta va bir xil fayllarni ochmasdan koʻrsa boʻladi: koʻz belgisi yoki boʻsh joy tugmasi. Belgilash endi Return bilan (koʻrsatib boʻlmaydigan qatorda boʻsh joy tugmasi ham belgilaydi).
- Tasdiqlash oynasi boʻlimlarga ajratilgan, belgini shu yerda olsa boʻladi, toʻq sariq belgi yonida sababi yozilgan.
- Ilovalar: sarlavhada soni turadi (jami hajmi axlat emas), qatorda oxirgi marta qachon ochilgani, tugma "Oʻchirish", natija "Figma oʻchirildi". Qoldiqlar papka nomi bilan emas, oddiy soʻz bilan: ilova sozlamalari, vaqtincha fayllar, saqlangan maʼlumotlar.
- "AI agentlar" va "Dasturchi axlati" jami yonida bexatarini ham yozadi, "Umumiy"dagi son bilan bir xil. Yon menyudagi "Katta fayllar" soniga bir xil fayllar ham kirdi, almashtirgichda har birining hajmi turadi.
- Panel: soʻralganda yopilmagan dastur yonida "Majburan yopish…" chiqadi va saqlanmagan ish yoʻqolishi aytiladi. Bazaga taklif qilinmaydi.
- Panel: internet tezligini oʻlchashda qancha qolgani koʻrinadi, "Toʻxtatish" bor (kartaning oʻzida ham).
- Panel: Savat qatorida Cubeam koʻchirgan hajm va "boʻshatish…" turadi, u ilovadagi tasdiq savolini ochadi.
- Panel: disk uzilayotganda "Uzilmoqda" yoziladi va panel ishlab turadi. Uzilmasa, faylni qaysi ilova ushlab turgani aytiladi.
- Panel: xotira holatiga hamma joyda bitta soʻz.
- Tekshiruvni toʻxtatsangiz yoki boʻlimni tozalab tugatsangiz, boshlangʻich sahifaga qaytarmaydi: oldingi natijalar joyida qoladi, "Umumiy" qaysi boʻlim hali koʻrilmaganini aytadi.
- Tekshiruv ketayotgani yon menyuda aylanma belgi bilan koʻrinadi, boʻlimning oʻzida "Tekshirilmoqda" turadi. "Umumiy" tekshirayotganda tayyor boʻlgan boʻlim darhol ochiladi, eng sekinini kutmaydi.
- Ilovani yopib ochsangiz, oxirgi natijalar joyida turadi (uch kungacha) va qachon tekshirilgani yoziladi. "Umumiy" lagan bilan ochiladi, "Oxirgi natijani koʻrish" shu yerda.
- Paneldagi "Joy boʻshatish" bugungi tayyor natijani ochadi, tekshiruvni boshidan boshlamaydi.
- Ikki yilga yaqin sana "24 oy oldin" emas, "2 yil oldin" deb yoziladi.
- Tozalanganlar Savatda turgan boʻlsa, "Umumiy" buni aytib turadi ("542 MB Savatda turibdi, joyi hali boʻshamagan") va shu yerdan oʻchirsa boʻladi. Ilovani yopib ochganda ham esda qoladi. Faqat Cubeam koʻchirgan narsalar oʻchadi, Savatdagi boshqa fayllarga tegilmaydi.
- "Umumiy"dagi "Tozalash" endi "Katta fayllar" va "Ilovalar"da oʻzingiz belgilaganlarni ham oladi va nechtaligini yozadi. Oldin ular indamay qolib ketardi.
- Koʻchmay qolgan narsalar: umumiy sababi, toʻliq roʻyxati va "Qayta urinish". Qayta urinish natijasi oldingisiga qoʻshiladi, "Qaytarish" ikkalasini ham qaytaradi.
- Tozalangandan keyin "Umumiy"da "0 B" va bosilmaydigan tugma oʻrniga "Hammasi toza" va keyingi foydali qadam turadi.
- Natija sahifasida "Qaytarish" (yoki ⌘Z): shu tozalashda Savatga koʻchgan hammasi oldingi joyiga qaytadi, roʻyxatlar va belgilar tozalashdan oldingidek boʻladi. Oʻrnida yangisi paydo boʻlgan boʻlsa, unga tegilmaydi, eskisi Savatda qoladi va bu aytiladi. Muzlatgich va darhol oʻchadigan narsalar bunga kirmaydi.
- Qayta tekshirganda qoʻlda qoʻyilgan va olingan belgilar saqlanadi, "Umumiy"dagi tekshiruvda ham. Belgilangan narsa yoʻqolgan yoki oʻzgargan boʻlsa, belgisi olinadi va nechtaligi aytiladi.
- Tozalash paytida nima boʻlayotgani koʻrinadi, Savatdan oʻchirishdagidek: qancha hajmdan qanchasi, nechta narsadan nechtasi, foizi, hozirgi narsaning nomi. "Toʻxtatish" (yoki Esc) hozirgi narsadan keyin toʻxtatadi, natija sahifasi "Toʻxtatildi" deydi va nechta narsa joyida qolganini aytadi. Bir zumda tugaydigan tozalashda raqamlar chiqmaydi.
- Ochiq turgan panel ikki barobar yengil: bitta yadroning 12,3% i oʻrniga 6,3% i (M1 Pro). Raqamlar avvalgidek aylanib almashadi, lekin har kadrda qayta chizilmaydi.
- Menyu qatoridagi panel yozib borayotganda oʻzi yopilib qolishi mumkin edi: roʻyxatga olingan dastur hisobi oʻqilguncha tugab qolsa. Endi bunday dastur shunchaki oʻtkazib yuboriladi.
- "Ulangan qurilmalar" da boshqa ishlab chiqaruvchilarning sichqoncha va klaviaturalari (masalan, Logitech MX Master 3S) quvvati ham foizda chiqadi. 20% va undan past boʻlsa, toʻq sariq rangda "Quvvati oz qoldi, zaryadlab qöying" deydi. Qurilma quvvatini aytmasa, hech narsa yozilmaydi.

## 0.9.0 (2026-12-25)
_Chiqqan kuni toʻxtatib turildi: menyu qatoridagi panel yopilib qolishi mumkin. Hammaga yana 0.8.2 taklif qilinadi._

- Menyu qatoridagi panelning birinchi sahifasi yangilandi: har bir qiymat oʻz kartasida, oxirgi besh daqiqa grafigi doim koʻrinib va yurib turadi. Tugmalar (Joy boʻshatish, Boʻshatish…, Tejash) kursorsiz ham joyida, kursor kelganda hech narsa siljimaydi yoki paydo boʻlmaydi.
- Kartadagi grafikda choʻqqini bossangiz, panel tepasida oʻsha soniya va uni band qilgan uch dastur chiqadi, qolgan kartalar ham oʻsha soniyani koʻrsatadi. "Hozirga qaytish" bilan qaytiladi. Qotish joyi grafikda toʻq sariq nuqta.
- Panel yopilib bir daqiqa ichida qayta ochilsa, qolgan joyidan davom etadi.
- Panel endi doim yozib boradi: har soniyada protsessor, xotira, disk, tarmoq va quvvat, oxirgi bir soat. Grafiklar panel ochilganda allaqachon toʻla.
- Grafikni bossangiz yoki sursangiz, oʻsha soniyada qaysi dasturlar ishlagani chiqadi: nomi, belgisi, qancha ishlatgani va hali ochiq boʻlsa yopish tugmasi. "5 daqiqa" va "1 soat" koʻrinishi bor.
- Mac qotib qolgan boʻlsa, panel buni birinchi aytadi: necha soniya, qachon va kim sababchi. Grafikda oʻsha joy toʻq sariq.
- Tozalash, Savatdan oʻchirish yoki muzlatish paytida oyna yopilsa, ish yarmida uzilmaydi: orqada davom etadi, Dockʼdagi belgi bosilsa oyna natijasi bilan qaytadi. Ilovadan chiqishda "Iş hali tugamadi" deb soʻraladi: tugatib chiqish, toʻxtatib chiqish yoki bekor qilish. Mac oʻchirilayotganda soʻralmaydi, hozirgi narsa tugatiladi va qolganiga tegilmaydi.
- Cubeam endi faqat M chipli (M1 va undan keyingi) Maclar uchun yigʻiladi. Intel Macʼdagi nusxaga bu versiya taklif qilinmaydi, u 0.8.2 da qoladi. Ilova 64 MB dan 33 MB ga, yuklanadigan fayl 19 MB dan 10 MB ga tushdi.
- Papkalar tezroq va yengilroq oʻqiladi (240 ming fayl, M1 Pro): qidirishda protsessor ishi 10,6 dan taxminan 3 soniyaga tushdi.
- macOS siqib qoʻygan fayllar hajmi 0 deb koʻrsatilardi, endi haqiqiy hajmi sanaladi. Ilovalar hajmi shuning hisobiga kattaroq chiqishi mumkin.

## 0.8.2 (2026-12-25)
- Savatdan oʻchirish paytida nima boʻlayotgani koʻrinadi: necha GB dan qanchasi, nechta narsa, foizi va hozir nima oʻchayotgani. Qolgan vaqt faqat taxmin barqaror boʻlsa yoziladi. Toʻxtatsa boʻladi (hozirgi narsa oxirigacha oʻchadi), boshqa boʻlimga oʻtsa davom etadi. Tozalik haqidagi soʻz faqat tugagach chiqadi, yonida boʻsh joy oldin va keyin.
- Ilova menyusida ikkita "Sozlamalar" bor edi: biri bizniki, biri macOSʼniki. Bittasi qoldi.
- macOS oʻzi qoʻshadigan menyular ham (Tahrir, Koʻrinish, Oyna, Yashirish, Chiqish) endi Cubeam tilida, til almashtirilganda darhol oʻzgaradi. Avval ular Mac tilida chiqardi.

## 0.8.1 (2026-12-25)
- Sayt va README 0.8.0 koʻrinishida, uch tilda: Mac shrifti, bitta moviy rang, boʻlimlar ilovadagi tartib va nomlarda, rasmlar chiqqan versiyadan. README rasmlarining qorongʻi koʻrinishi ham bor. Sinov nusxasi panel sahifalarini bitta ishga tushishda ketma-ket koʻrsatadi (`CUBEAM_BAR="home/light disk/dark"`).
- Yordamchini ulash sahifasi soddalashdi: 1. kalit oling, 2. shu yerga qoʻying. Har bir xizmat bitta qatorda, narxi va qisqa izohi bilan, bosilsa kalit beriladigan sahifa ochiladi. Kalit qoʻyilgach, uning kimniki ekani va shu xizmatning toʻliq sharti aytiladi, yuborishdan oldin.
- Yon menyudagi disk ruxsati yozuvi qisqardi: belgi, "Toʻliq disk ruxsati yoʻq" va "Ruxsat berish". Ruxsat berilgan, lekin hali ishlamagan boʻlsa, "Nima qilay?" ikki qadamni koʻrsatadi.
- Sozlamalar oynasi ochiq turganda panelda qilingan oʻzgarish darhol koʻrinadi (lagan yonidagi son, Mac yonganda chiqishi, menyu qatoridan olish).
- Savatdan oʻchirish: tugma ikki marta bosilsa ikkinchi oʻchirish birinchisi oʻchirganlarini "oʻchirib boʻlmadi" deb sanardi. Endi oʻchirish ketayotganda tugma yopiq va "Öçirilmoqda…" deydi.
- Savatdan allaqachon ketgan narsa xato emas. Yakun oynasi ilovaga qaytilganda Savatni qayta koʻradi va eski xatoni olib tashlaydi.
- Yozishga yopiq papka va qulflangan fayllar ham oʻchadi. Disk ruxsati faqat u haqiqatan yoʻq boʻlsa soʻraladi.

## 0.8.0 (2026-12-25)
- Oʻqish osonlashdi: butun ilova va menyu qatoridagi panel macOS ning oʻz shriftida, uch tilda bir xil. Eng kichik yozuv 11 dan 12 ga, roʻyxatdagi nomlar 13 dan 14 ga oʻsdi, izohlar ancha toʻqlashdi, qatorlar orasi kengaydi. Oʻlchamlar 21 xildan 10 taga tushdi.
- Bosiladigan soʻzlar (Qayta tekshirish, Hammasini tanlash, Ogohlantirish) endi tugma rangida, oddiy matndan ajralib turadi. Paneldagi kataklarda ichkariga olib kiradigan belgi doim koʻrinadi.
- "Keraksiz fayllar"da har qatorda takrorlanadigan "bugun" olib tashlandi. Panelda sahifa matni ortidan lagan koʻrinib turmaydi.
- Ranglar tinchlandi: butun ilova va panelda bitta moviy, toʻq sariq faqat ogohlantirishda. Boʻlim laganlari oq-moviy boʻldi, changi kamaydi, natijalar sahifasida lagan kichik va butun turadi. Har Macʼning oʻz lagani rangini saqlaydi.
- Disk xaritasi, disk tarixi va xotira sahifasi ham moviyning och-toʻqlarida: qancha katta boʻlsa, shuncha toʻq. Qorongʻi koʻrinishda savol oynalari fondan ajralib turadi.
- Menyu qatoridagi belgi soddalashdi: bitta halqa va yirikroq gul.
- Yon menyu 12 tadan 9 taga tushdi. Bir savolga javob beradigan boʻlimlar bitta qatorda, tepasidan almashtiriladi: qidiruv va yordamchi, katta va bir xil fayllar, disk xaritasi va tarixi. AI agentlar, Dasturchi axlati va Muzlatgich "Dasturchilar uchun" sarlavhasi ostida, faqat dasturchi vositalari bor Macʼda chiqadi (Koʻrinish menyusidan yoqib-oʻchirsa ham boʻladi).
- "Umumiy"da raqamlar jamlanadi: yuqoridagi son pastdagi bexatar qatorlar yigʻindisiga teng, oʻzingiz tanlaydigan narsalar alohida turadi.
- "Keraksiz fayllar"da `com.tinyspeck.slackmacgap` oʻrniga Slack: har ilova oʻz nomi va belgisi bilan.
- Kundalik boʻlimlarda texnik soʻzlar oddiyiga almashdi: kesh "vaqtincha fayllar", jurnal "eski ish yozuvlari", worktree "loyiha nusxasi". Qidiruv eski soʻzlarni ham, yangilarini ham tushunadi.
- Menyu qatoridagi panel tinchroq: hammasi joyida boʻlsa katakda faqat nom, son va chiziq. Muammo boʻlsa, u ikki soʻzda yoziladi va yechim tugmasi darhol koʻrinadi. Uxlatish va sozlamalar belgisi yoniga yozuv qoʻshildi. Loyihalar va portlar faqat dasturchi vositalari bor Macʼda chiqadi.
- Birinchi ochilishda bitta sahifa Cubeam nima qilishi va nima qilmasligini aytadi: avval soʻraydi, fayllar Savatga koʻchadi, hech narsa Macʼdan chiqmaydi. Til ham, ruxsat ham shu yerda. Keyin Yordam menyusidan ochsa boʻladi.
- Sozlamalar oynasi (⌘, yoki ilova nomi yonidagi belgi): toʻrt sahifa, asosiy, menyu qatori, ogohlantirish va yordamchi. Har sozlama belgi, qisqa nom va kichik rasm bilan: menyu qatorida nima turishi, xabar qanday kelishi oldindan koʻrinadi. Yoqilgani moviy. Panelning oʻz sozlamalari ham shu koʻrinishda.
- Klaviatura: ↑↓ roʻyxatda yuradi, probel belgilaydi, → ilova qoldiqlarini ochadi, ⌘⏎ tozalaydi, ⌘1–⌘9 boʻlimlar, ⌘R qayta tekshirish.
- Boʻsh sahifalar keyingi qadamni aytadi: qaysi boʻlimda yana joy topilishi mumkin yoki qanday qidirib koʻrish kerak.
- Tozalangandan keyin asosiy tugma "Tayyor". Savatdan ham oʻchirish yonida oddiy tugma boʻlib turadi va avvalgidek alohida tasdiq soʻraydi.
- Yangilanish oynasi: necha MB dan qanchasi yuklangani, foizi, tezligi va qolgan vaqti koʻrinadi. Ostida uch bosqich: yuklash, faylni tekshirish, oʻrnatish. Internet jim qolsa yoki tozalash tugashi kutilsa, oyna buni aytadi. Yuklanadigan hajm rozilikdan oldin ham yozilgan.

## 0.7.1 (2026-12-25)
- Fikr bildirish: ilova nomi yonidagi "Fikr" tugmasi (Yordam menyusida ham). Xato, taklif yoki savol yoziladi, xabar qanday ketishi oʻsha oynaning oʻzida koʻrinadi. U Telegram bot orqali muallifga boradi, odamning ismi va fayllari haqida hech narsa qoʻshilmaydi. Javobni Telegramda olsa boʻladi.
- Toʻliq disk ruxsati toʻgʻri taniladi. Cubeam uni bitta faylni ochib bilardi, macOS 27.3 da esa oʻsha fayl boʻlmasligi mumkin: ruxsat berilgan boʻlsa ham "yoʻq" derdi, disk tarixining kundalik yozuvi ham yurmasdi.
- Ruxsat haqidagi yozuv ruxsat ishlashi bilan oʻzi yoʻqoladi va uni yopib qoʻyish mumkin.
- Sayt va GitHub sahifasi rus va ingliz tillarida ham bor: matni, menyu paneli va ilova rasmlari oʻsha tilda. Til sahifaning tepasidan tanlanadi.
- Naqsh nomlaridagi ikki imlo xatosi tuzatildi (kulollari, qoʻchqorogʻi).

## 0.7.0 (2026-12-25)
- Muzlatgich: uzoq tegilmagan loyihalar oʻchirilmasdan bitta faylga siqiladi, git tarixi, saqlanmagan ishlar, ruxsat va havolalar bilan. Asli faqat arxiv baytma-bayt tekshirilgandan keyin Savatga koʻchadi. Kerak boʻlganda bir bosishda joyiga qaytadi, Cubeam boʻlmasa macOS oʻzi ochadi.
- Disk tarixi: "disk nega toʻldi?" degan savolga aniq javob ("Seshanba kuni Xcode 14,2 GB qoʻshdi"). Oxirgi 30 kun abr atlasi koʻrinishidagi tasmada: har kun bitta sarv, balandligi oʻsha kuni qoʻshilgan joy. Kunga yoki dasturga bosilsa, faqat oʻshaniki yorishadi.
- Tarix birinchi kundanoq bor: oxirgi 30 kun fayllar diskka tushgan sanadan tiklanadi, keyingi kunlar aniq oʻlchanadi.
- Bashorat: shu surʼatda disk necha kunda va qaysi sanada toʻlishi ilovada, menyu qatoridagi panelda va, yoqilsa, ikki hafta oldin xabar boʻlib aytiladi. Panelda oxirgi haftada kim eng koʻp qoʻshgani ham bor.
- Jonli lagan: har bir Macʼning oʻz oʻzbek naqshi bor va u hech qachon oʻzgarmaydi. Birinchi tozalashda chang ostidan chiqadi, disk toza tursa oʻttiz kun davomida gullaydi, disk toʻlsa yana chang bosadi. "Umumiy"dagi laganga bosilsa, naqsh qaysi maktabdan ekani va har gulning maʼnosi koʻrinadi.
- Laganni doʻstlarga rasm yoki 7 soniyalik video qilib yuborish mumkin. Ichida Mac va fayllar haqida hech narsa yoʻq.
- Menyu qatoridagi belgi va panelda ham shu Macʼning lagani turadi.
- Ilova belgisi yangi laganda: Rishton anori, oʻrtasida sakkiz qirrali yulduz.
- AI yordamchi (⌘K): muammo oddiy gap bilan aytiladi, Claude, OpenAI yoki Gemini odamning oʻz kaliti bilan reja tuzadi. Nima yuborilishi oldindan koʻrinadi, tanlash va tasdiqlash odamda qoladi. Kalitsiz ham ilova toʻliq ishlaydi.
- Toʻliq disk ruxsati berilgani bilan ishlamasa, yozuv nima qilishni aytadi (roʻyxatdan olib, qayta qoʻshish).
- AI agentlar boʻlimi (oldingi Worktreeʼlar): Claude Code, Cursor, Codex, Windsurf, Antigravity va boshqalardan qolgan worktree, kesh, eski versiya, suhbat, vaqtinchalik fayl va modellar bir joyda, turlarga ajratilgan. Suhbat va modellar oldindan belgilanmaydi, kirish kalitlari, sozlama va xotira roʻyxatga ham chiqmaydi.
- Codex, Cursor, Grok va Windsurf yaratgan worktreeʼlar ham agentniki deb taniladi.
- Dasturchi axlati Hugging Face papkasini butunligicha taklif qilmaydi: ichida kirish kaliti bor edi.
- GitHub sahifasi va sayt yangi lagan bilan: AI agentlar, disk tarixi, muzlatgich, AI yordamchi va jonli lagan boʻlimlari qoʻshildi. Muqovadagi lagan supurilgach gullaydi.

## 0.6.0 (2026-12-25)
- Dasturchi axlati boʻlimi: Xcode, simulyatorlar, paketlar keshi, muharrirlar, Android, Docker.
- Ilova boshqa papkaga koʻchirilsa, ogohlantirish oʻzi qayta roʻyxatdan oʻtadi.
- Disk xaritasi: diskdagi papkalar laganga boʻlak boʻlib chiziladi, bosib ichiga kiriladi. Oq joy boʻsh joyni bildiradi.
- Menyu qatoridagi Cubeam: disk, xotira, protsessor, batareya, tarmoq va loyihalar holati, Mac nega sekinlashgani bir gapda. Unutilgan serverni toʻxtatish, ogʻir ilovani yopish, internet tezligini oʻlchash, uxlatmay turish shu yerning oʻzida. Kataklar tanlanadi va joyi almashadi.
- Bir xil fayllar: ikki marta saqlangan rasm, video va hujjatlar mazmuni boʻyicha topiladi. Bittasi doim joyida qoladi, qaysi biri ekanini tanlash mumkin.
- Rus va ingliz tillari: butun interfeys, songa mos shakllar, oʻlchov birliklari, qidiruv misollari. Til ilova nomi yonidan almashtiriladi.
- Ruscha matn uchun Montserrat va Google Sans.
- Qidiruv qayta ishlandi: kundalik fayllar ham topiladi (100 MB dan kichiklari ham), uch tildagi oddiy gaplar, eski va yangi imlo, kirill va xatoli yozuv tushuniladi.
- Hech narsa topilmasa, qaysi shart xalaqit bergani yoki oʻxshash nomlar koʻrsatiladi.

## 0.5.0 (2026-12-25)
- Worktreeʼlar koʻpayib, disk toʻla boshlasa ogohlantiradi. Foydalanuvchi yoqmaguncha oʻchiq.
- Yangi shriftlar: sarlavha va raqamlarga Red Hat Display, matnga Red Hat Text. Harf va qator oraligʻi qayta sozlandi.

## 0.4.0 (2026-12-25)
- GitHubʼdagi birinchi ochiq versiya. Eski nusxa (0.3.9 sinov yigʻmasi) GitHub orqali 0.4.0 ga yangilanib, qayta ochilgani tekshirildi.
- Aqlli qidiruv (⌘F): oddiy gapni hajm, muddat, tur, joy va nomga ajratadi. Hammasi Macʼning oʻzida, tarmoqsiz.
- Qidiruvning oʻz lagani: Afrosiyobdan topilgan yozuvli kosalar uslubida, qora va qizil.
- Ilova Developer ID bilan imzolanadi, Apple tekshiruvidan oʻtkaziladi (`scripts/notarize.sh`). Yangilanish kaliti yaratildi.
- Kesh va jurnallarda oxirgi oʻzgargan vaqti koʻrinadi.

## 0.3.0 (2026-12-25)
- Yangi versiya haqida xabar va ixtiyoriy yangilash (Sparkle, GitHub Releases). Imzo kaliti yaratilmaguncha oʻchiq.
- `scripts/release.sh`: zip, imzo va `appcast.xml`.

## 0.2.0 (2026-12-25)
- Interfeys yangi oʻzbek alifbosida (Ö, Ğ, Ş, Ç). Ilova hali eski nomida.
- Google Fonts shriftlari: sarlavha va raqamlarga Noto Serif Display, matnga Geist.

## 0.1.0 (2026-12-25)
Birinchi versiya: Claude worktreeʼlari, keraksiz fayllar, katta fayllar, ilovalarni qoldigʻi bilan oʻchirish.
