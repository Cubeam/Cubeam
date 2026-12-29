@testable import CubeamCore

/// What ordinary people ask a Mac about, the way they type it: Uzbek in three spellings, Russian, English.
enum WishPhrases {
    struct Row: Sendable, CustomStringConvertible {
        let sentence: String, wish: Wish?
        var description: String { sentence }
        init(_ s: String, _ w: Wish?) { sentence = s; wish = w }
    }
    private static let gb: Int64 = 1_000_000_000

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
