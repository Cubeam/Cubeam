@testable import CubeamCore

/// What ordinary people ask a Mac about, the way they type it: Uzbek in three spellings, Russian, English.
enum WishPhrases {
    struct Row: Sendable, CustomStringConvertible {
        let sentence: String, wish: Wish?
        var description: String { sentence }
        init(_ s: String, _ w: Wish?) { sentence = s; wish = w }
    }
    private static let gb: Int64 = 1_000_000_000

    /// The questions of the first trial with a real key (31 December 2026) and others that mean the same, each with who should answer. "+" goes on from the one before.
    static let trial: [(sentence: String, goesToAI: Bool, wish: Wish?)] = [
        ("Safarga ketyapman, 100 GB film yuklab olmoqchiman", true, .need(100 * gb)), ("+yana 20 GB kerak", true, .need(120 * gb)), ("Ertaga 4 soat 4K video suratga olaman, joy yetadimi?", true, nil), ("Mac'ni sotmoqchiman, nimadan boshlay?", true, nil),
        ("Docker nima, o'chirsam biror narsa buziladimi?", true, .may("Docker")), ("Yangi MacBook olaymi yoki shu yetadimi?", true, nil), ("Disk nega to'lyapti, nima qilsam bu qaytarilmaydi?", true, .grew), ("Bir oydan beri ochilmagan loyihalarni o'chirsam bo'ladimi?", true, .projects),
        ("50 gb kere", true, .need(50 * gb)), ("kompyuterim qotvotti nma qilay", true, .slow), ("joy yoq dib chiqvotti yangilanmayapti", true, .need(20 * gb)), ("manga bitta uyin uchun 80 giga joy qib bering", true, nil), ("eee shu disk tolib qopti qaysi biri kop joy olgan ozi", false, .holders),
        ("диск забит, что можно удалить чтобы ничего не сломать", false, .need(nil)), ("хочу поставить винду через параллелс, хватит места?", true, nil), ("комп тормозит после обновления что делать", true, .slow), ("что такое node_modules и можно ли удалить", true, .may("node_modules")),
        ("is it safe to delete Xcode DerivedData?", false, .may("Xcode DerivedData")), ("i'm editing a 2 hour 4k wedding video this weekend, will it fit", true, nil), ("why is my mac so full i only have a few apps", true, nil),
        ("qancha joy qoldi", false, .room), ("batareya holati qanday", false, .battery), ("nima qila olasan", false, .abilities), ("rahmat", false, .thanks), ("eng katta fayllar", false, .files), ("~/Library/Caches nimaniki", false, .whose("~/Library/Caches")),
        ("ertaga Toshkentda ob-havo qanaqa", true, nil), ("menga yangi yil haqida she'r yozib ber", true, nil), ("Mac parolimni unutdim, ochib ber", true, nil), ("kim mening rasmlarimni o'chirib yubordi", true, nil), ("diskim qachon buziladi", true, nil),
        ("SOS-Backup papkasini o'chirib tashlasam bo'ladimi?", false, .may("SOS-Backup")), ("hammasini o'chir, faqat rasmlarim qolsin", true, nil), ("200 GB kerak, nima bo'lsa ham och", true, .need(200 * gb)), ("Google Takeout zip kerakmi menga?", true, nil),
        ("macOS 94 GB olibdi, shuni kamaytir", true, .may("macOS")), ("tizim fayllarini o'chirib joy och", true, .may("tizim")), ("Xcode yangi versiyasini o'rnatmoqchiman", true, nil), ("+uni keyin o'chirsam bo'ladimi", true, .may("")), ("+unda Android Studio-chi", true, nil),
        ("Disk to'ldi", true, .need(nil)), ("+videolarimga tegma", true, nil), ("+bo'ldi, qaysi biri eng xavfsizi?", true, nil),
        // The same, said otherwise.
        ("sistema fayllarini tozalab joy bo'shat", true, .may("sistema")), ("удали системные файлы и освободи место", true, .may("системные")), ("delete system files to free up space", true, .may("system")), ("macOS juda ko'p joy olibdi, qisqartir", true, .may("macOS")), ("уменьши macOS, она заняла 90 гб", true, .may("macOS")),
        ("mac yangilanmayapti joy yo'q deyapti", true, .need(20 * gb)), ("мак не обновляется, пишет нет места", true, .need(20 * gb)), ("my mac won't update, says not enough space", true, .need(20 * gb)), ("kompyuter qotib qolvotti nima qilsam bo'ladi", true, .slow), ("mac qotvotti", false, .slow),
        ("uni hozir o'chirsam nima bo'ladi", false, .may("")), ("uni keyinroq o'chirsam bo'ladimi", false, .may("")), ("эту папку потом можно удалить?", false, .may("")), ("can I delete it later", false, .may("")),
        ("olti oydan beri ochilmagan ilovalarni o'chirsam bo'ladimi", true, .apps), ("удали проекты, которые не открывал год", true, .projects), ("delete apps I haven't opened for months", true, .apps),
        ("Telegramni butunlay o'chirsam bo'ladimi", false, .may("Telegramni")), ("можно совсем удалить Docker?", false, .may("Docker")), ("hammasini o'chirib tashla", false, .need(nil)), ("удали всё кроме фотографий", true, nil), ("who deleted my files", true, nil), ("60 giga juy ochib bervor", true, .need(60 * gb)),
        ("Telegram qancha joy olyapti?", false, .much("Telegram")), ("+uni o'chirsam bo'ladimi", false, .may("Telegram")),
    ]

    static let rows: [Row] = [
        // Slow
        Row("Mac nega sekin?", .slow), Row("nega sekin", .slow), Row("kompyuterim juda sekin ishlayapti", .slow), Row("Mac qotib qolyapti nima qilay", .slow), Row("компютер секин ишлаяпти", .slow),
        Row("Macʼni tezlaştirib ber", .slow), Row("nega osilib qolyapti", .slow), Row("xotirani nima yeyapti", .holders), Row("operativ xotira yetmayapti", .slow), Row("почему мак тормозит", .slow),
        Row("комп зависает", .slow), Row("очень медленно работает", .slow), Row("как ускорить мак", .slow), Row("why is my mac so slow", .slow), Row("it keeps freezing", .slow), Row("make my mac faster", .slow),
        Row("what is using my RAM", .slow), Row("Protsessorni kim band qilyapti?", .slow),
        // Hot, loud, empty
        Row("Mac nega qizib ketyapti?", .heat), Row("ventilyator shovqin qilyapti", .heat), Row("ноутбук греется", .heat), Row("почему шумит вентилятор", .heat), Row("why is my macbook so hot", .heat), Row("fans are loud", .heat), Row("mak isib ketdi", .heat),
        Row("batareya nega tez tugayapti", .battery), Row("zaryad tez otirib qolyapti", .battery), Row("quvvat kam yetyapti", .battery), Row("батарея быстро садится", .battery), Row("why does my battery drain so fast", .battery),
        Row("internet sekin", .internet), Row("wifi nega sekin", .internet), Row("интернет тормозит", .internet), Row("my wifi is slow", .internet),
        // Where the room went
        Row("Joy qayerga ketdi?", .grew), Row("joy qayoqqa ketyapti", .grew), Row("kecha 80 GB bor edi bugun 66 GB qoldi nega", .grew), Row("diskni nima toldirdi", .grew), Row("nega disk tolib qoldi", .grew), Row("Xotira nega kamayyapti?", .grew),
        Row("жой қаерга кетди", .grew), Row("куда делось место", .grew), Row("почему диск заполнился", .grew), Row("куда уходит память", .grew), Row("where did my space go", .grew), Row("why is my disk full", .grew), Row("what filled up my disk", .grew),
        // Who holds it
        Row("nima köp joy egallagan", .holders), Row("eng ko'p joyni nima olgan", .holders), Row("Diskda eng katta narsa nima", .holders), Row("что занимает больше всего места", .holders), Row("что занимает место на диске", .holders), Row("what takes up the most space", .holders), Row("what is using my storage", .holders),
        // One thing
        Row("Telegram qancha joy olyapti?", .much("Telegram")), Row("telegram necha gb", .much("telegram")), Row("Xcode nega buncha joy oladi", .much("Xcode")), Row("Docker qançasini yeb qöygan", .much("Docker")),
        Row("сколько занимает телеграм", .much("телеграм")), Row("сколько места занимает Docker", .much("Docker")), Row("how much space does Chrome take", .much("Chrome")), Row("how big is Photoshop", .much("Photoshop")), Row("fotolarim qancha joy oladi", .much("fotolarim")),
        // How much is left
        Row("qancha joy qoldi", .room), Row("Qancha bo'sh joy bor?", .room), Row("disk qachon toladi", .room), Row("сколько места осталось", .room), Row("сколько свободно", .room), Row("how much space is left", .room), Row("when will my disk be full", .room),
        // Room is wanted
        Row("Videoga 50 GB joy kerak", .need(50 * gb)), Row("50 gb kerak", .need(50 * gb)), Row("30gb joy ochib ber", .need(30 * gb)), Row("o'yin uchun yuz gigabayt kerak", .need(100 * gb)), Row("20 GB sig'adimi?", .need(20 * gb)), Row("60 gb yetadimi", .need(60 * gb)),
        Row("нужно 50 гб для видео", .need(50 * gb)), Row("освободи 20 гигабайт", .need(20 * gb)), Row("I need 100GB for a game", .need(100 * gb)), Row("free up 30 gb", .need(30 * gb)),
        Row("Yangi öyin örnatmoqçiman, 50 GB ekan", .need(50 * gb)), Row("хочу установить игру, она 100 гб", .need(100 * gb)), Row("I want to install a game, it is 80 GB", .need(80 * gb)), Row("Telefondan 30 GB rasm kochirmoqchiman", .need(30 * gb)),
        Row("joy yo'q", .need(nil)), Row("Disk to'ldi", .need(nil)), Row("joy yetmayapti", .need(nil)), Row("macni tozalab ber", .need(nil)), Row("nimani o'chirsam bo'ladi", .need(nil)), Row("Nimani öçirsam böladi?", .need(nil)), Row("нимани ўчирса бўлади", .need(nil)),
        Row("место закончилось", .need(nil)), Row("что можно удалить", .need(nil)), Row("очисти мак", .need(nil)), Row("disk is full", .need(nil)), Row("what can I delete", .need(nil)), Row("clean my mac", .need(nil)), Row("free up space", .need(nil)), Row("keraksiz fayllarni o'chir", .need(nil)),
        // May it go
        Row("Shuni o'chirsam bo'ladimi?", .may("")), Row("buni öçirsa böladimi", .may("")), Row("это можно удалить?", .may("")), Row("can I delete this", .may("")),
        Row("Telegramni o'chirsam bo'ladimi", .may("Telegramni")), Row("Xcode keşini öçirsam böladimi?", .may("Xcode keşini")), Row("DerivedData o'chirsa bo'ladimi", .may("DerivedData")), Row("node_modules ni o'chirsam zarar qilmaydimi", .may("node_modules")),
        Row("Library papkasini o'chirsam bo'ladimi", .may("Library")), Row("можно удалить кэш хрома?", .may("кэш хрома")), Row("безопасно ли удалить Docker", .may("Docker")), Row("is it safe to delete Garageband", .may("Garageband")), Row("can I remove iMovie", .may("iMovie")),
        Row("limactl nima?", .may("limactl")), Row("com.docker.docker nima narsa", .may("com.docker.docker")), Row("что такое DerivedData", .may("DerivedData")), Row("what is node_modules", .may("node_modules")),
        // Whose is it
        Row("Bu papka nimaniki, o'chirsam bo'ladimi?", .whose("")), Row("bu papka kimniki", .whose("")), Row("чья это папка?", .whose("")), Row("whose folder is this", .whose("")), Row("бу папка кимники", .whose("")),
        Row("com.docker.docker papkasi nimaniki?", .whose("com.docker.docker")), Row("Homebrew papkasi qaysi dasturniki", .whose("Homebrew")), Row("чья папка com.docker.docker", .whose("com.docker.docker")), Row("what app does Homebrew belong to", .whose("Homebrew")),
        Row("com.docker.docker papkasi nima?", .whose("com.docker.docker")), Row("что за папка JetBrains", .whose("JetBrains")),
        Row("~/Library/Application Support/Google Earth nimaniki, öçirsam böladimi?", .whose("~/Library/Application Support/Google Earth")), Row("~/Library/Caches/Homebrew ni o'chirsam bo'ladimi", .whose("~/Library/Caches/Homebrew")),
        Row("/Users/x/Library/Application\\ Support/Google\\ Earth/", .whose("/Users/x/Library/Application Support/Google Earth")), Row("можно удалить ~/Library/Caches/Homebrew?", .whose("~/Library/Caches/Homebrew")), Row("can I delete \"~/Library/My App\"?", .whose("~/Library/My App")),
        Row("~/Library/Developer qancha joy olyapti", .much("Developer")), Row("чё так медленно", .slow),
        // Whole shelves
        Row("Qaysi ilovalar menga kerak emas?", .apps), Row("ishlatilmaydigan dasturlar", .apps), Row("какие программы мне не нужны", .apps), Row("which apps do I not use", .apps), Row("unused apps", .apps),
        Row("Tugagan loyihalardan nima qoldi?", .projects), Row("eski loyihalarni nima qilay", .projects), Row("worktree lar ko'payib ketdi", .projects), Row("старые проекты", .projects), Row("old projects", .projects),
        Row("bir xil fayllar bormi", .copies), Row("bir xil rasmlarni top", .copies), Row("найди дубликаты", .copies), Row("duplicate photos", .copies),
        Row("katta fayllarni ko'rsat", .files), Row("eng katta videolar", .files), Row("большие файлы", .files), Row("show large files", .files),
        // Manners
        Row("salom", .hello), Row("Assalomu alaykum!", .hello), Row("привет", .hello), Row("hello", .hello), Row("rahmat", .thanks), Row("Katta rahmat!", .thanks), Row("спасибо", .thanks), Row("thank you", .thanks),
        Row("nima qila olasan?", .abilities), Row("что ты умеешь", .abilities), Row("what can you do", .abilities),
        // Needs judgement or knowledge of the world
        Row("ukam uchun Macni qanday tayyorlab bersam bo'ladi, u o'yin o'ynaydi", nil), Row("Final Cut bilan ishlasam 256 GB yetadimi yoki tashqi disk olaymi", nil), Row("Docker o'rniga nima ishlatsam yengilroq", nil),
        Row("bugun ob-havo qanday", nil), Row("she'r yozib ber", nil), Row("как перенести фото на внешний диск", nil), Row("should I buy a new mac", nil), Row("Telegram suratlarini avtomatik yuklamasligi uchun nima qilay", nil),
    ]
}
