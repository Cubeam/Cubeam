# Fikr boti

Ilovadagi "Fikr" oynasidan kelgan xabarni muallifning Telegramiga olib boradi, javobni esa odamga qaytaradi. Cloudflare Workersʼda ishlaydi, bepul tarif yetadi.

## Joylash
1. Telegramda [@BotFather](https://t.me/BotFather) ga `/newbot` yozing, nom va `bot` bilan tugaydigan username bering. U bergan kalitni hech kimga yubormang.
2. Terminalda `node bot/setup.mjs`. Kalitni soʻraydi (ekranda koʻrinmaydi), Telegramda START bosishni kutadi, Cloudflareʼga kirgizadi, hammasini joylab, sinov xabarini yuboradi.
3. Oxirida chiqqan manzilni `Resources/Info.plist` dagi `CubeamFeedback` ga yozing.

Ilova `cubeam-fikr` manziliga yozadi (`door/`): u kelganini shu botga uzatadi, oʻzida kalit yoʻq. Joylash: avval `bot/` da, keyin `bot/door/` da `npx wrangler@4 deploy`. `chinni-fikr` manzili oʻchirilmaydi: 0.23.0 gacha nusxalar oʻsha yerga yozadi.

Telegramda koʻrinadigan nomi, tavsifi va rasmi: `profile.mjs` va `avatar.jpg`, ularni ham `setup.mjs` qoʻyadi.

Kalit oʻgʻirlangan boʻlsa: BotFatherʼda `/revoke`, keyin yana `node bot/setup.mjs`.

## Ishlatish
Odamning xabariga Telegramda oddiy javob yozilsa, bot uni oʻsha odamga yetkazadi. Hamma fikrlarni topish: `#cubeam` deb qidirish (0.23.0 gacha nusxalardan kelgani `#chinni`).

Ilovadan qoʻshilgan rasm xabarga javob boʻlib, uning tagida keladi (koʻpi bilan 3 ta). Server uni saqlamaydi, bazaga faqat sonini yozadi.

Xabar tagidagi "Yuboruvçi" tugmasi kim yozganini ochadi (vaqti, IP manzil yoki Telegram ismi va ID). Shu yerda xabarni dalil sifatida saqlash va yuboruvchini bloklash mumkin.

## Saqlangan fikrlar
Nusxasi yopiq bazada turadi (`schema.sql`). Oʻqish: `node bot/read.mjs 30` (oxirgi 30 kun), qoʻshib yuborilgan ishlar jurnali: `node bot/read.mjs jurnal <raqam>`, yuboruvchi haqida hech narsa koʻrsatmaydi. IP manzillar 90 kun ichida oʻchadi, dalil deb belgilanganidan tashqari.

Bazani yangi hisobda ochish: `bot/` ichida `npx wrangler@4 d1 create cubeam-fikr`, chiqqan `database_id` ni `wrangler.jsonc` ga yozing. Jadvallarni `setup.mjs` oʻzi yaratadi.

## Sinash
`node --test bot/*.test.mjs`. Telegramsiz: `node bot/pretend.mjs 8788`.
