import Foundation

/// Russian and English for every Uzbek text in the code. `TranslationTests` fails when one is missing.
/// Three lines each: the Uzbek exactly as in the code with `%@` for a value, then Russian, then English.
/// `%1` is the first value; `{1:файл|файла|файлов}` and `{1:file|files}` choose the form that goes with it.
///
/// Words kept the same everywhere: Savat is "Корзина" and "Trash"; bexatar is "безопасно" and "safe"; keş "кэш", "cache";
/// iş yozuvi "запись о работе", "activity record"; loyiha nusxasi "копия проекта", "project copy"; qoldiq "остатки", "leftovers"; tekşiriş "проверить", "scan"; tozalaş "очистить", "clean up".
/// Worktree, commit, branch, merge, rebase and folder names stay as they are. Russian speaks to the person as "вы".
enum Translations {
    static let table: [String: [Language: String]] = {
        var out: [String: [Language: String]] = [:]
        for block in source.components(separatedBy: "\n\n") {
            let lines = block.split(separator: "\n").map { String($0).replacingOccurrences(of: "\\n", with: "\n") }
            guard lines.count == 3 else { assertionFailure("three lines expected: \(block)"); continue }
            out[lines[0]] = [.ru: lines[1], .en: lines[2]]
        }
        return out
    }()

    private static let source = #"""
Qidiruv
Поиск
Search

Boş sahifa
Главная
Home

Loyiha nusxalari
Копии проектов
Project copies

AI agentlar
ИИ-агенты
AI agents

Dasturçi axlati
Разработка
Developer junk

Keraksiz fayllar
Лишние файлы
Junk files

Katta fayllar
Большие файлы
Large files

Bir xil fayllar
Дубликаты
Duplicates

Ilovalar
Приложения
Apps

Disk orbitasi
Орбита диска
Disk orbit

Nimani izlaş kerak
Что найти
What to find

Fayl nomi, turi, hajmi yoki sanasini yozing
Укажите имя, тип, размер или дату файла
Enter the name, kind, size or date of a file

Git örnatilmagan. Loyiha nusxalari tekşirilmadi
Git не установлен. Копии проектов не проверены
Git is not installed. Project copies were not scanned

%@ tasi Savatdan öçirilmadi. Töliq disk ruxsati kerak
Не удалено из Корзины: %1. Нужен полный доступ к диску
%1 could not be deleted from the Trash. Full disk access is needed

%@ tasi Savatdan öçirilmadi. Keyinroq qayta urinib köring
Не удалено из Корзины: %1. Попробуйте позже
%1 could not be deleted from the Trash. Try again later

%@ tasi Savatdan öçirilmadi. Ularni Finderʼda öçiriş kerak
Не удалено из Корзины: %1. Удалить можно в Finder
%1 could not be deleted from the Trash. Delete {1:it|them} in Finder

Finderʼda öçiriş kerak
Нужно удалить в Finder
Has to be deleted in Finder

macOS paroli söralişi mumkin
macOS может запросить пароль
macOS may ask for the password

Savatni oçiş
Открыть Корзину
Open the Trash

Oldingi köçiriş yakunlandi. Savatda: %@
Прежнее перемещение завершено. В Корзине: %1
An earlier move is finished. In the Trash: %1

Keraksiz loyiha nusxalari haqida xabar
Уведомления о лишних копиях проектов
Notify about unneeded project copies

Yangi versiyani tekşiriş…
Проверить обновления…
Check for Updates…

bugun
сегодня
today

keça
вчера
yesterday

%@ kun oldin
%1 {1:день|дня|дней} назад
%1 {1:day|days} ago

%@ oy oldin
%1 мес. назад
%1 {1:month|months} ago

%@ yil oldin
%1 {1:год|года|лет} назад
%1 {1:year|years} ago

Qayta tekşiriş
Проверить снова
Scan again

%@ ta topildi
Найдено: %1
%1 found

%@ tanlandi
Выбрано %1
%1 selected

Tozalaş
Очистить
Clean up

%@ Savatga köçiriladi
Будет перемещено в Корзину: %1
%1 will move to the Trash

%@ ta fayl qölda tanlangan. Yana bir körib çiqing
Файлов выбрано вручную: %1. Просмотрите их ещё раз
%1 {1:file|files} selected by hand. Please check once more

Bekor qiliş
Отмена
Cancel

Savatga köçiriş
В Корзину
Move to Trash

Finderʼda körsatiş
Показать в Finder
Show in Finder

%@ ta
%1 шт.
%1

Belgini oliş
Снять выбор
Deselect

Bexatar fayllar
Безопасно удалить
Safe to delete

Bexatarlarini tanlaş
Выбрать безопасные
Select safe ones

%@ ta qoldiq, %@
%1 {1:остаток|остатка|остатков}, %2
%1 {1:leftover|leftovers}, %2

Qoldiqlarni körsatiş
Показать остатки
Show leftovers

%@ ta topildi, jami %@
Найдено: %1, всего %2
%1 found, %2 in all

%@ ta katta fayl
%1 {1:большой файл|больших файла|больших файлов}
%1 large {1:file|files}

%@ ta ilova
%1 {1:приложение|приложения|приложений}
%1 {1:app|apps}

%@ tasi bir oy oçilmagan
%1 не открывали месяц
%1 unopened for a month

%@ oçilgan
Открывали %1
Opened %1

Disk hajmi %@
Объём диска %1
Disk size %1

Töliq disk ruxsati yöq
Нет полного доступа
No full disk access

Ruxsat aniqlanmadi
Доступ не обнаружен
Access not detected

Hal qiliş yöli
Как исправить
How to fix it

Ruxsat berilgan bölsa, dasturni qayta işga tuşiriş lozim
Если доступ предоставлен, перезапустите приложение
If access was given, restart the app

Natija bölmasa, Cubeamʼni röyxatdan − bilan olib taşlab, + bilan qayta qöşing
Если не помогло, удалите Cubeam из списка кнопкой − и добавьте снова кнопкой +
If that does not help, remove Cubeam from the list with − and add it again with +

Til
Язык
Language

Qayta yoziş
Написать заново
Write again

1 GB dan katta eski videolar
старые видео больше 1 ГБ
old videos over 1 GB

bir oydan beri oçilmagan loyiha nusxalari
копии проектов, не открытые месяц
project copies not opened for a month

eng katta 10 ta fayl
10 самых больших файлов
10 largest files

yarim yildan beri işlatilmagan ilovalar
приложения, не открытые полгода
apps not used for half a year

Qidiruv faqat şu Macʼda bajariladi
Поиск выполняется только на этом Mac
The search runs on this Mac only

Ilova qoldiqlari
Остатки приложений
App leftovers

Olib taşlaş
Убрать
Remove

%@ ta topildi, %@
Найдено: %1, %2
%1 found, %2

Mac tekşirilmoqda
Проверка Mac
Scanning your Mac

Töxtatiş
Остановить
Stop

%@ hali tekşirilmagan
Ещё не проверено: %1
Not scanned yet: %1

Tekşiriş
Проверить
Scan

Qidirilmoqda
Поиск
Searching

Natija topilmadi
Ничего не найдено
No results

nimani öçirsam böladi
что можно удалить
what can I delete

Bunday nom aniqlanmadi, usiz qidirildi
Такое имя не найдено, поиск выполнен без него
No such name was found, searched without it

“%@” şartisiz %@ ta natija
Без условия «%1» результатов: %2
%2 {2:result|results} without “%1”

Şartni oliş
Убрать условие
Remove it

Öxşaş natijalar:
Похожие результаты:
Similar results:

Boşlanmoqda
Запуск
Starting

Tozalanmoqda
Очистка
Cleaning up

Fayllar köçirilmadi
Файлы не перемещены
No files were moved

Tayyor
Готово
Done

%@ tasi öçirilmadi
Не удалено: %1
%1 not deleted

%@ tasi öçirilmadi: %@
Не удалено (%1): %2
%1 not deleted: %2

Yangi versiya örnatilmadi. Keyinroq qayta urinib köring
Новая версия не установлена. Повторите попытку позже
The new version was not installed. Please try again later

Yangilaş uçun Cubeamʼni Applications papkasiga köçiriş kerak
Для обновления Cubeam нужно переместить в папку «Программы»
To update, Cubeam must be moved to the Applications folder

Yangi versiyani yuklab bölmadi. Keyinroq qayta urinib köring
Не удалось загрузить новую версию. Повторите попытку позже
The new version could not be downloaded. Please try again later

Yuklangan fayl imzosi tasdiqlanmadi. Yangi versiya örnatilmadi
Подпись загруженного файла не подтверждена. Новая версия не установлена
The signature of the download was not confirmed. The new version was not installed

Yangi versiya mavjud
Доступна новая версия
A new version is available

Yangi versiya qidirilmoqda
Поиск новой версии
Looking for an update

Eng yangi versiya örnatilgan
Установлена последняя версия
The latest version is installed

Yuklanmoqda
Загрузка
Downloading

Örnatilmoqda
Установка
Installing

Fayl tekşirilmoqda
Проверка файла
Checking the file

Tozalaş tugaşi kutilmoqda
Ожидание окончания очистки
Waiting for the clean-up

Boşlangan iş tugaşi kutilmoqda
Ожидание окончания начатой работы
Waiting for the current task

Tozalaş hali tugamadi. Keyinroq qayta urinib köring
Очистка ещё не закончена. Попробуйте позже
The clean-up is not over yet. Try again later

Boşlangan iş hali tugamadi. Keyinroq qayta urinib köring
Начатая работа ещё не закончена. Попробуйте позже
The current task is not over yet. Try again later

Cubeam öçirilmoqda
Удаление Cubeam
Removing Cubeam

Yangi versiya yuklanmadi
Новая версия не загружена
The new version was not downloaded

Internet aloqasi uzildi
Соединение с интернетом прервано
The internet connection was lost

Cubeam %@ örnatildi
Cubeam %1 установлен
Cubeam %1 is installed

Yangi versiya tozalaşdan keyin avtomatik örnatiladi
Новая версия установится автоматически после очистки
The new version installs automatically after the clean-up

Internetdan javob kutilmoqda
Ожидание ответа из интернета
Waiting for the internet

Ulanmoqda
Подключение
Connecting

%@ soniya qoldi
{1:Осталась|Осталось|Осталось} %1 {1:секунда|секунды|секунд}
%1 {1:second|seconds} left

%@ daqiqa qoldi
{1:Осталась|Осталось|Осталось} %1 {1:минута|минуты|минут}
%1 {1:minute|minutes} left

Yangilaş bajarilmadi
Обновление не выполнено
The update failed

Hozirgi versiya %@
Текущая версия %1
Current version %1

Hozirgi versiya %@. Hajmi %@
Текущая версия %1. Размер %2
Current version %1. Size %2

Dastur avtomatik qayta işga tuşadi
Программа перезапустится автоматически
The app restarts automatically

Tanlangan papka: %@
Выбранная папка: %1
Selected folder: %1

“%@” içida keraksiz fayllar aniqlanmadi
В «%1» лишних файлов не обнаружено
No junk files found in “%1”

Yakunlanmoqda
Завершение
Finishing

Keyinroq
Позже
Later

Yangilaş
Обновить
Update

Yopiş
Закрыть
Close

%@ foiz
%1 {1:процент|процента|процентов}
%1 percent

Kuting
Подождите
Please wait

Loyiha nusxalari %@ joy egalladi
Копии проектов занимают %1
Project copies take up %1

Diskda %@ böş joy qoldi.
На диске осталось %1.
%1 left on the disk.

Sozlamani oçiş
Открыть настройки
Open settings

macOS sozlamalarida Cubeam xabarlariga ruxsat berilmagan.
В настройках macOS уведомления от Cubeam запрещены.
Notifications from Cubeam are off in macOS settings.

macOS sozlamalarida Cubeamʼga fonda işlaş taqiqlangan.
В настройках macOS для Cubeam запрещена работа в фоне.
macOS settings do not allow Cubeam to run in the background.

Cubeamʼni Applications papkasiga köçiriş kerak
Cubeam нужно перенести в «Программы»
Cubeam must be moved to Applications

Dastur örnatiş oynasidan oçilgan. Cubeamʼni Applications papkasiga sudrang va öşa yerdan oçing.
Программа открыта из окна установки. Перетащите Cubeam в папку Applications и откройте его оттуда.
The app was opened from the install window. Drag Cubeam to Applications and open it from there.

Örnatiş oynasini oçiş
Открыть окно установки
Open the install window

Cubeam örnatilgan
Cubeam установлен
Cubeam is installed

Dastur örnatiş oynasidan oçilgan. Applications papkasidagi Cubeamʼni oçing.
Программа открыта из окна установки. Откройте Cubeam из папки «Программы».
The app was opened from the install window. Open Cubeam from Applications.

Örnatilganini oçiş
Открыть установленный
Open the installed one

Cubeamʼni Applications papkasiga köçiriş kerak.
Cubeam нужно переместить в папку «Программы».
Cubeam must be moved to the Applications folder.

Diskda böş joy kamayganda yuboriladi
Приходит, когда на диске остаётся мало места
Sent when free space runs low

macOS ruxsat bermadi.
macOS не разрешила.
macOS did not allow it.

Ogohlantiriş
Уведомления
Alerts

Hozir oçiq
Сейчас открыто
Open now

%@ hozir oçiq, avval yopiladi
Приложение «%1» открыто, сначала оно закроется
%1 is open and will be closed first

%@ ta ilova hozir oçiq, avval yopiladi
%1 {1:приложение открыто, сначала оно закроется|приложения открыты, сначала они закроются|приложений открыто, сначала они закроются}
%1 apps are open and will be closed first

%@ yopilmoqda
Закрывается %1
Closing %1

%@ ta ilova yopilmoqda
{1:Закрывается|Закрываются|Закрываются} %1 {1:приложение|приложения|приложений}
Closing %1 apps

Ilova saqlaş haqida sörayotgan bölişi mumkin
Возможно, приложение спрашивает о сохранении
The app may be asking whether to save

Ilovalarning vaqtinça fayllari
Временные файлы приложений
Temporary app files

Eski iş yozuvlari
Старые записи о работе
Old activity records

Kerak bölganda qayta yaratiladi
Создаётся заново при необходимости
Created again when needed

Ilova işi davomida yozilgan
Записано во время работы приложения
Written while the app was running

Yaqinda işlatilgan
Недавно использовали
Used recently

Ruxsat etilgan joydan taşqarida
Вне разрешённого места
Outside the allowed area

Himoyalangan joy
Защищённое место
A protected place

Topilmadi, allaqaçon öçirilgan
Не найдено, уже удалено
Not found, already removed

Bu loyiha nusxasi emas
Это не копия проекта
Not a project copy

Tekşiruvdan keyin özgargan: %@
Изменилось после проверки: %1
Changed since the scan: %1

Ilova yopilmadi, şuning uçun joyida qoldi
Приложение не закрылось, поэтому осталось на месте
The app did not close, so it stayed where it was

Ilova oçiq. Avval uni yoping
Приложение открыто. Сначала закройте его
The app is open. Close it first

macOS ruxsat bermadi
macOS не разрешила
macOS did not allow it

Qulflangan. Finderʼda qulfini oçiş kerak
Файл защищён. Снимите защиту в Finder
It is locked. Unlock it in Finder

Parol kiritilmadi
Пароль не введён
No password was entered

Himoyalangan fayllarni Savatga köçiriş uçun parol kerak.
Нужен пароль, чтобы переместить защищённые файлы в Корзину.
The password is needed to move protected files to the Trash.

Himoyalangan joydan olingan. Finder orqali qaytariş kerak
Взято из защищённого места. Вернуть нужно через Finder
Taken from a protected place. Finder can put it back

%@ kundan beri tegilmagan
Не трогали %1 {1:день|дня|дней}
Untouched for %1 {1:day|days}

%@ haftadan beri tegilmagan
Не трогали %1 {1:неделю|недели|недель}
Untouched for %1 {1:week|weeks}

%@ oydan beri tegilmagan
Не трогали %1 {1:месяц|месяца|месяцев}
Untouched for %1 {1:month|months}

%@ yildan beri tegilmagan
Не трогали %1 {1:год|года|лет}
Untouched for %1 {1:year|years}

Oxirgi %@ kun
{1:Последний|Последние|Последние} %1 {1:день|дня|дней}
Last %1 {1:day|days}

Oxirgi %@ hafta
{1:Последняя|Последние|Последние} %1 {1:неделя|недели|недель}
Last %1 {1:week|weeks}

Oxirgi %@ oy
{1:Последний|Последние|Последние} %1 {1:месяц|месяца|месяцев}
Last %1 {1:month|months}

Oxirgi %@ yil
{1:Последний|Последние|Последние} %1 {1:год|года|лет}
Last %1 {1:year|years}

Loyiha nusxasi
Копия проекта
Project copy

Iş yozuvi
Запись о работе
Activity record

Ilova qoldiği
Остатки приложений
App leftovers

Ilova
Приложение
App

Video
Видео
Video

Rasm
Изображение
Image

Audio
Аудио
Audio

Arxiv
Архив
Archive

Örnatuvçi
Установщик
Installer

Hujjat
Документ
Document

AI modeli
Модель ИИ
AI model

Virtual maşina
Виртуальная машина
Virtual machine

Baza nusxasi
Копия базы
Database copy

%@ dan %@ gaça
От %1 до %2
%1 to %2

%@ dan kiçik
Меньше %1
Under %1

%@ dan katta
Больше %1
Over %1

Bugun
Сегодня
Today

Iş stolida
На рабочем столе
On the desktop

Yuklab olinganlarda
В загрузках
In Downloads

Bexatar
Безопасно
Safe

Hozir işlatilmoqda
Сейчас используется
In use now

hozir işlatilmoqda
сейчас используется
in use now

Kattasidan boşlab
Сначала большие
Largest first

Kiçigidan boşlab
Сначала маленькие
Smallest first

Eskisidan boşlab
Сначала старые
Oldest first

Yangisidan boşlab
Сначала новые
Newest first

Işi tugamagan nusxaga kerak: %@
Нужно незаконченной копии: %1
Needed by an unfinished copy: %1

Git uni qulflab qöygan
Git его заблокировал
Locked by git

%@ ta commit faqat şu yerda bor
%1 commit есть только здесь
%1 {1:commit exists|commits exist} only here

Saqlanmagan özgarişlar: %@ ta fayl
Несохранённые изменения: %1 {1:файл|файла|файлов}
Unsaved changes: %1 {1:file|files}

Tugallanmagan merge yoki rebase bor
Есть незавершённый merge или rebase
An unfinished merge or rebase

Içida boşqa repozitoriy bor
Внутри есть другой репозиторий
Another repository inside

Gitʼda yöq fayl bor: %@
Есть файл, которого нет в git: %1
A file git does not have: %1

%@ ta commit serverga yuborilmagan, branchʼda qoladi
Не отправлено на сервер: %1 commit, в branch останется
%1 {1:commit|commits} not pushed, kept in the branch

Hammasi serverda saqlangan
Всё сохранено на сервере
Everything is saved on the server

Hammasi serverda, lekin pull request topilmadi
Всё на сервере, но pull request не найден
All on the server, but no pull request found

Hammasi serverda, lekin işi tugagani aniq emas
Всё на сервере, но работа, возможно, идёт
All on the server, but work may still go on

Git holatini öqib bölmadi
Не удалось прочитать состояние git
Could not read the git state

git endi bu papkani kuzatadi
git теперь следит за этой папкой
git now tracks this folder

Fayllar
Файлы
Files

Ekran rasmi
Снимок экрана
Screenshot

Ekran yozuvi
Запись экрана
Screen recording

Hujjatlar papkasida
В папке «Документы»
In Documents

Rasmlar papkasida
В папке «Изображения»
In Pictures

Videolar papkasida
В папке «Фильмы»
In Movies

Musiqa papkasida
В папке «Музыка»
In Music

%@ tozalanadi
Будет очищено: %1
%1 will be cleaned up

%@ tasi butunlay öçiriladi, ularni qayta tiklab bölmaydi
Будет удалено навсегда: %1. Восстановить их нельзя
%1 will be deleted for good and cannot be restored

Hammasini tanlaş
Выбрать все
Select all

Disk
Диск
Disk

Uy papkasi
Домашняя папка
Home folder

macOS va boşqalar
macOS и прочее
macOS and the rest

Umumiy nusxalar
Общее для копий
Shared by copies

Böş joy
Свободно
Free space

Qolgan %@ tasi
Остальные: %1
Others: %1

Qolganlari
Остальное
The rest

Orqaga
Назад
Back

Tozalaşdan oldingi holat
Состояние до очистки
As it was before cleaning

macOS, uning xizmat fayllari va himoyalangan papkalar
macOS, её служебные файлы и защищённые папки
macOS, its service files and protected folders

Himoyalangan qism
Защищённая часть
Protected part

tizim va uning yuklamalari
система и её загрузки
system and downloads

xotiradan köçirilgan
перенесено из памяти
moved out of memory

macOS yopib qöygan
закрыто системой
closed by macOS

Xcode uçun yuklangan
Загружено для Xcode
Downloaded for Xcode

Tizimning özi va u yuklab olgan qismlar
Сама система и загруженные ею компоненты
The system itself and the parts it has downloaded

Qidiruv indeksi, xizmat bazalari va ruxsat berilmagan papkalar
Индекс поиска, служебные базы и папки без доступа
Search index, service databases and folders without access

%@ simulyatori
Симулятор %1
%1 simulator

Bir neça nusxa uçun umumiy joy. Barça nusxalar öçirilganda böşaydi
Общее место нескольких копий. Освободится после удаления всех
Space shared by several copies. It comes free when all of them are deleted

Barça papkalarni köriş uçun töliq disk ruxsati kerak
Чтобы видеть все папки, нужен полный доступ к диску
Full disk access is needed to see all folders

“%@” bölimida tozalanadi
Очищается в разделе «%1»
Cleaned in “%1”

%@ qismi “%@” bölimida tozalanadi
%1 очищается в разделе «%2»
%1 cleaned in “%2”

“%@” bölimida %@ tozalanadi, %@ qölda tanlanadi
В разделе «%1» очищается %2, вручную выбирается %3
In “%1”: %2 is cleaned, %3 is selected by hand

“%@” bölimida %@ qölda tanlanadi
В разделе «%1» вручную выбирается %2
In “%1”: %2 is selected by hand

%@, %@ ta joyda
%1, в %2 {2:месте|местах|местах}
%1, in %2 {2:place|places}

macOS fayllari
Файлы macOS
macOS files

Android ilovalarini yaratiş uçun kerak. Android Studioʼda öçiriladi
Нужно для создания приложений Android. Удаляется в Android Studio
Needed to make Android apps. Deleted in Android Studio

Macʼda işlaydigan Android telefoni. Android Studioʼda öçiriladi
Телефон Android, работающий на Mac. Удаляется в Android Studio
An Android phone that runs on the Mac. Deleted in Android Studio

Konteyner va obrazlar. Docker ilovasida tozalanadi
Контейнеры и образы. Очищаются в приложении Docker
Containers and images. Cleaned in the Docker app

Konteyner va obrazlar saqlanadigan virtual kompyuter
Виртуальный компьютер с контейнерами и образами
A virtual computer with containers and images

Virtual kompyuterlar. UTM ilovasida öçiriladi
Виртуальные компьютеры. Удаляются в приложении UTM
Virtual computers. Deleted in the UTM app

Suhbatlardagi rasm va videolar. Telegram sozlamalarida tozalanadi
Фото и видео из чатов. Очищаются в настройках Telegram
Photos and videos from chats. Cleaned in Telegram settings

Brauzer maʼlumotlari: tarix, saytlar va kengaytmalar
Данные браузера: история, сайты и расширения
Browser data: history, sites and extensions

Kengaytmalar, sozlamalar va loyihalar tarixi
Расширения, настройки и история проектов
Extensions, settings and project history

iCloud Driveʼdagi fayllarning Macʼdagi nusxasi
Копии файлов из iCloud Drive на этом Mac
Copies of iCloud Drive files on this Mac

Steam ilovasida öçiriladi
Удаляется в приложении Steam
Deleted in the Steam app

Unity Hubʼda öçiriladi
Удаляется в Unity Hub
Deleted in Unity Hub

%@ kutubxonasi
Библиотека %1
%1 library

%@ manba kodi
Исходный код %1
%1 source code

%@ emulyator tizimi
%1 для эмулятора
%1 for the emulator

Emulyator: %@
Эмулятор: %1
Emulator: %1

Sinov simulyatorlari
Тестовые симуляторы
Test simulators

Hozir işlatilmoqda. Keyinroq qayta urinib köring
Сейчас используется. Попробуйте позже
In use now. Try again later

Tegişli dastur öçira olmadi
Соответствующая программа не смогла удалить
Its own program could not delete it

Paketlar keşi
Кэш пакетов
Package caches

Oçilmaydigan simulyatorlar
Нерабочие симуляторы
Simulators that cannot open

Boşqa keş
Другой кэш
Other caches

Kerak bölganda qayta yuklanadi
При необходимости скачается заново
Downloaded again when needed

Yuklab olingan model, qayta yuklaş uzoq vaqt oladi
Скачанная модель, качать заново долго
Downloaded model, slow to get again

Sinov brauzerlari, keyin qölda qayta yuklanadi
Браузеры для тестов, скачать заново придётся вручную
Test browsers, you would have to download them again yourself

yiğilgan kod
собранный код
compiled code

keş
кэш
cache

kengaytma fayllari
файлы расширений
extension files

%@ qayta yaratadi
%1 создаст заново
%1 recreates it

Yiğiş natijasi, Xcode qayta yiğadi
Результат сборки, Xcode соберёт заново
Build output, Xcode builds it again

Xcode qayta yaratadi
Xcode создаст заново
Xcode recreates it

Xcode qayta yuklaydi
Xcode скачает заново
Xcode downloads it again

Hujjatlar keşi
Кэш документации
Documentation cache

Çiqarilgan ilova nusxalari, qayta tiklanmaydi
Выпущенные сборки приложений, не восстановятся
Released app builds, cannot be made again

Şu versiyali iPhone ulansa, qayta köçiriladi
Скопируется снова, если подключить iPhone с этой версией
Copied again when an iPhone with this version is connected

iPhone fayllari
Файлы iPhone
iPhone files

Şu versiyali soat ulansa, qayta köçiriladi
Скопируется снова, если подключить часы с этой версией
Copied again when a watch with this version is connected

Apple Watch fayllari
Файлы Apple Watch
Apple Watch files

Simulyator oçilganda qayta yaratiladi
Создастся заново при запуске симулятора
Recreated when a simulator opens

Simulyator keşi
Кэш симулятора
Simulator cache

Avtomatik sinovdan qolgan simulyator nusxasi
Копия симулятора от автотестов
Simulator copy left by automated tests

Sinov nusxasi
Тестовая копия
Test copy

npx vositalari
Инструменты npx
npx tools

Işlayotgan vosita şu papkada bölişi mumkin
В этой папке может быть работающий инструмент
A tool in use may be in this folder

Yarn (yangi)
Yarn (новый)
Yarn (new)

Loyihalar kutubxonani şu yerdan oçadi
Проекты берут библиотеки отсюда
Projects load their libraries from here

Python loyihalarining kutubxonalari ham şu yerda
Здесь и библиотеки проектов на Python
The libraries of Python projects are here too

Kod özgarişlari tarixi (Local History) ham şu yerda
Здесь и история изменений кода (Local History)
The history of code changes (Local History) is here too

pnpm ombori
Хранилище pnpm
pnpm store

Loyihalar bilan umumiy, kamroq joy böşaşi mumkin
Общее с проектами, может освободиться меньше
Shared with projects, may free less

Composer (eski joyi)
Composer (старое место)
Composer (old location)

Swift paketlari
Пакеты Swift
Swift packages

Go yiğiş keşi
Кэш сборки Go
Go build cache

Go qayta yiğadi
Go соберёт заново
Go builds it again

Gradle versiyalari
Версии Gradle
Gradle versions

Qölda örnatilgan kutubxonalar ham bölişi mumkin
Могут быть и библиотеки, установленные вручную
May hold libraries installed by hand

Dart va Flutter
Dart и Flutter
Dart and Flutter

Loyihalarda pub get qayta işga tuşirilişi kerak
В проектах нужно будет снова выполнить pub get
Projects need pub get again

Android SDK keşi
Кэш Android SDK
Android SDK cache

Emulyator, içida ilovalari va maʼlumotlari bor
Эмулятор со своими приложениями и данными
Emulator with its apps and data

Emulyator
Эмулятор
Emulator

Emulyatorlar uçun kerak, qayta yuklab olinadi
Нужен эмуляторам, можно скачать заново
Emulators need it, can be downloaded again

Tizim fayli
Образ системы
System image

PyTorch modellari
Модели PyTorch
PyTorch models

Vazifasi aniqlanmadi
Назначение не определено
Purpose not identified

Işlayotgan uvx vositalari şu papkada bölişi mumkin
В этой папке могут быть работающие инструменты uvx
uvx tools in use may be in this folder

Hozir işlamoqda. Avval öçiriş kerak
Сейчас запущен. Сначала его нужно выключить
Running now. Shut it down first

Içida sinov ilovalari va maʼlumotlari bor
Внутри тестовые приложения и данные
Holds test apps and their data

%@ örnatilmagan, bu simulyator oçilmaydi
%1 не установлена, этот симулятор не откроется
%1 is not installed, this simulator cannot open

Savatga tuşmaydi, butunlay öçiriladi. %@
Удаляется навсегда, минуя Корзину. %1
Deleted for good, skips the Trash. %1

%@ tizimi
Система %1
%1 system

Kerak bölganda Xcodeʼdan qayta yuklanadi
Можно снова скачать из Xcode
Can be downloaded again from Xcode

Yiğiş keşi
Кэш сборки
Build cache

Keyingi yiğişda qayta yaratiladi
Создастся заново при следующей сборке
Recreated on the next build

Nomsiz obrazlar
Образы без имени
Images without a name

Konteynerlarda işlatilmaydi
Не используются контейнерами
Not used by any container

Simulyatorlar
Симуляторы
Simulators

Kod muharrirlari
Редакторы кода
Code editors

Menyu qatorida körsatiş
Показывать в строке меню
Show in the menu bar

%@ yopilmadi. Oçiq oynalarni yopganingizga işonç hosil qiling
%1 не закрывается. Убедитесь, что закрыли открытые окна
%1 did not quit. Please make sure its windows are closed

macOS buni töxtatişga ruxsat bermadi
macOS не разрешила это остановить
macOS did not allow stopping this

Töxtatiş buyruği yuborildi, jarayon davom etmoqda
Команда остановки отправлена, процесс продолжается
Told to stop, still running

macOS ruxsat bermadi. Tizim sozlamalarida Kiriş obyektlari bölimidan yoqiş kerak
macOS не дала разрешения. Включите в Системных настройках, раздел «Объекты входа»
macOS did not allow it. Turn it on in System Settings, under Login Items

Yöq
Нет
No

W
Вт
W

%@/s
%1/с
%1/s

Mbit/s
Мбит/с
Mbit/s

1 daqiqadan kam
меньше минуты
under a minute

%@ daqiqa
%1 мин
%1 min

%@ soat
%1 ч
%1 h

%@ kun
%1 {1:день|дня|дней}
%1 {1:day|days}

%@ soat %@ daqiqa
%1 ч %2 мин
%1 h %2 min

Ekran xizmati
Служба экрана
Screen service

macOS xizmatlari
Службы macOS
macOS services

Suratlar tahlili
Анализ фото
Photo analysis

macOS yangilanişi
Обновление macOS
macOS update

Baza
База данных
Database

Boşqalar
Остальное
Other

Xotira
Память
Memory

Protsessor
Процессор
Processor

Loyihalar
Проекты
Projects

Sozlamalar
Настройки
Settings

Savat
Корзина
Trash

Diskdagi böş joy
Свободное место
Free space

Protsessor yuklamasi
Загрузка процессора
Processor load

Çip harorati
Температура чипа
Chip temperature

Hammasi joyida
Всё в порядке
All is well

Xotira yetişmayapti
Не хватает памяти
Not enough memory

Xotira kam qoldi
Памяти мало
Running low on memory

Mac qizib ketgan
Mac перегрелся
Your Mac is hot

Diskda joy qolmadi
На диске нет места
The disk is full

Protsessor töla band
Процессор загружен
Processor is maxed out

macOS fonda işlamoqda
macOS работает в фоне
macOS is working in the background

Quvvat tejalmoqda
Экономия энергии
Saving power

Joy böşatiş
Освободить место
Free up space

Böşatiş
Освободить
Free up

Ölçaş
Измерить
Speed test

tokda
от сети
plugged in

%@ böş
%1 свободно
%1 free

Disk qaçon tölişi haqidagi maʼlumotni yiğiş uçun yana kamida %@ kunlik kuzatuv talab qilinadi.
Для прогноза заполнения диска требуется ещё минимум %1 {1:день|дня|дней} наблюдения.
At least %1 more {1:day|days} of observation {1:is|are} needed to tell when the disk will fill up.

Oxirgi %@ kunda %@ joy egallandi
За последние %1 {1:день|дня|дней} занято %2
%2 taken up in the last %1 {1:day|days}

Şu surʼatda disk bugun töladi
При таком темпе место закончится сегодня
At this pace the disk will be full today

Şu surʼatda disk taxminan %@ kunda töladi
При таком темпе места примерно на %1 {1:день|дня|дней}
At this pace the disk will be full in about %1 {1:day|days}

Şu surʼatda disk taxminan bir haftada töladi
При таком темпе места примерно на неделю
At this pace the disk will be full in about a week

Şu surʼatda disk taxminan %@ haftada töladi
При таком темпе места примерно на %1 {1:неделю|недели|недель}
At this pace the disk will be full in about %1 {1:week|weeks}

Şu surʼatda disk taxminan %@ oyda töladi
При таком темпе места примерно на %1 {1:месяц|месяца|месяцев}
At this pace the disk will be full in about %1 {1:month|months}

Şu surʼatda disk töladi
При таком темпе диск полон
Disk full at this pace

Şu surʼatda disk kamida bir yil tölmaydi.
При таком темпе диск не заполнится ещё как минимум год.
At this pace the disk will not fill up for at least a year.

Yetarli
Хватает
Enough left

Kam qoldi
Остаётся мало
Running low

Yetişmayapti
Не хватает
Not enough

%@ band
%1 занято
%1 used

%@da töladi
зарядится через %1
full in %1

Zaryadlanmoqda
Заряжается
Charging

Töla, tokda
Заряжена, от сети
Full, plugged in

Tokka ulangan
От сети
Plugged in

Yana %@
Ещё %1
%1 left

Batareyada
От батареи
On battery

Ulanmagan
Не подключено
Not connected

himoyasiz
без защиты
not protected

Kabel
Кабель
Cable

Ulangan
Подключено
Connected

Bu Wi‑Fi himoyalangan (%@). Parolini bilmagan odam yuborgan narsangizni öqiy olmaydi.
Этот Wi‑Fi защищён (%1). Кто не знает пароля, не прочтёт то, что вы отправляете.
This Wi‑Fi is protected (%1). Nobody without the password can read what you send.

Bu Wi‑Fi himoyasi eskirgan (%@). Router sozlamasidan WPA2 yoki WPA3 ni tanlang.
Защита этого Wi‑Fi устарела (%1). Выберите WPA2 или WPA3 в настройках роутера.
This Wi‑Fi uses outdated protection (%1). Choose WPA2 or WPA3 in the router settings.

Bu Wi‑Fi himoyasiz. Parol va tölovlarni VPN orqali yoki telefon internetida qiling.
Этот Wi‑Fi без защиты. Пароли и платежи лучше через VPN или мобильный интернет.
This Wi‑Fi is not protected. Use a VPN or your phone’s internet for passwords and payments.

macOS bu Wi‑Fi himoyasi haqida maʼlumot bermadi.
macOS не сообщила о защите этого Wi‑Fi.
macOS did not say how this Wi‑Fi is protected.

%@ ta Claude
Claude: %1
%1 Claude {1:session|sessions}

%@ ta nusxa
%1 {1:копия|копии|копий}
%1 {1:copy|copies}

%@ şu orqali işlaydi
Через него работает %1
%1 depends on it

%@dan beri oçiq, Mac bilan yonadi
Работает %1, запускается вместе с Mac
Running for %1, starts with the Mac

%@dan beri oçiq
Работает %1
Running for %1

%@dan beri oçiq, ulanişlar yöq
Работает %1, подключений нет
Running for %1, no connections

%@ yopilsinmi? Saqlanmagan özgarişlar bölsa, ilova ogohlantiradi.
Закрыть %1? О несохранённых изменениях приложение предупредит.
Close %1? It will warn about unsaved changes.

%@ ta unutilgan server töxtatilsinmi? %@ xotira böşaydi, kodga tegilmaydi.
Остановить %1 {1:забытый сервер|забытых сервера|забытых серверов}? Освободится %2 памяти, код не изменится.
Stop %1 forgotten {1:server|servers}? %2 of memory will be freed, the code is not touched.

Baza töxtatilsinmi? Unga ulangan saytlar işlamay qoladi.
Остановить базу данных? Связанные с ней сайты перестанут работать.
Stop the database? Sites that use it will stop working.

%@ töxtatilsinmi? %@ oçilmay qoladi, kodga tegilmaydi.
Остановить %1? %2 перестанет открываться, код не изменится.
Stop %1? %2 will no longer open, the code is not touched.

%@ töxtatilsinmi? Uning sayti oçilmay qoladi, kodga tegilmaydi.
Остановить %1? Сайт перестанет открываться, код не изменится.
Stop %1? Its site will no longer open, the code is not touched.

%@ Mac qayta yonganda avtomatik işga tuşadi.
%1 После перезагрузки Mac запустится автоматически.
%1 It starts automatically when the Mac restarts.

%@ Boşqa dastur uni qayta işga tuşirişi mumkin.
%1 Другая программа может запустить его снова.
%1 Another program may start it again.

%@ loyihasida Claude töxtatilsinmi? Joriy iş yakunlanmaydi, suhbat saqlanadi.
Остановить Claude в проекте %1? Текущая работа прервётся, чат сохранится.
Stop Claude in %1? Its current work will be cut off, the chat is kept.

%@ loyihasida %@ töxtatilsinmi? Joriy iş yakunlanmaydi.
Остановить %2 в проекте %1? Текущая работа прервётся.
Stop %2 in %1? Its current work will be cut off.

Mac uyqu rejimiga ötadi. Işlayotgan %@ ta Claude vaqtinça töxtaydi.
Mac перейдёт в режим сна. Работающих Claude будет приостановлено: %1.
The Mac will go to sleep. %1 working Claude {1:session|sessions} will pause.

Mac uyqu rejimiga ötadi
Mac перейдёт в режим сна
The Mac will go to sleep

Hozir
Сейчас
Now

%@ oldin
%1 назад
%1 ago

Mac %@ soniya qotdi
Mac завис на %1 {1:секунду|секунды|секунд}
Your Mac froze for %1 {1:second|seconds}

Keça
Вчера
Yesterday

%@ soniya oldin
%1 с назад
%1 s ago

Körişga ruxsat yöq
Нет доступа
No access

Dasturçilar uçun bölimlar
Разделы для разработчиков
Sections for developers

Vaqtinça fayl
Временный файл
Temporary file

tugayapti
садится
running out

himoyalangan
защищён
protected

himoyasi eski
защита устарела
old protection

macOS özi
Сама macOS
macOS itself

hozir
сейчас
now

Ventilyator
Вентилятор
Fan

ventilyator
вентилятор
fan

Işlaş vaqti
Время работы
Uptime

band
занято
in use

Yadrolar
Ядра
Cores

Örtaça
Средний
Fair

Yoqilgan
Включён
On

Öçiq
Выключен
Off

Qayta ölçaş
Измерить снова
Measure again

Oçiş
Открыть
Open

1 soat
1 час
1 hour

Mac yonganda işga tuşiriş
Запускать вместе с Mac
Open at login

Menyu qatoridan olib taşlaş
Убрать из строки меню
Remove from the menu bar

Nusxa oliş
Скопировать
Copy

Böş
Пусто
Empty

Cubeamʼni oçiş
Открыть Cubeam
Open Cubeam

Uyqu rejimi
Режим сна
Sleep

Tezlikni ölçaş
Измерить скорость
Measure speed

Rasmlar
Фото и картинки
Pictures

Videolar
Видео
Videos

Ovoz va musiqa
Звук и музыка
Audio and music

Hujjatlar
Документы
Documents

Arxiv va örnatuvçilar
Архивы и установщики
Archives and installers

Boşqa fayllar
Другие файлы
Other files

fayl özgargan
файл изменился
the file has changed

boşqa nusxasi qolmagan
другой копии не осталось
no other copy is left

Kattaroq köriş
Посмотреть крупнее
View larger

%@ ta bir xil fayl, har biri %@
%1 {1:одинаковый файл|одинаковых файла|одинаковых файлов}, каждый %2
%1 identical {1:file|files}, %2 each

Yana %@ tasini körsatiş
Показать ещё %1
Show %1 more

Yana %@ ta nusxa diskda alohida joy egallamaydi
Ещё копий, не занимающих отдельного места: %1
%1 more {1:copy takes|copies take} no space of {1:its|their} own

Şu nusxani saqlaş
Сохранить эту копию
Keep this copy

saqlanadi
сохранится
kept

Keraksizlarini tanlaş
Выбрать лишние
Select extras

Har bir fayldan kamida bitta nusxa saqlanadi
От каждого файла сохраняется хотя бы одна копия
At least one copy of every file is kept

Yordamçi
Помощник
Assistant

Videoga 50 GB joy kerak
Нужно 50 ГБ для видео
I need 50 GB for a video

Mac nega sekin?
Почему Mac тормозит?
Why is my Mac slow?

Qaysi ilovalar menga kerak emas?
Какие приложения мне не нужны?
Which apps don’t I need?

AI kalitini\nulaş
Подключение\nключа ИИ
Connect\nan AI key

API kalit
API-ключ
API key

Tekşirilmoqda
Проверка
Checking

Ulaş
Подключить
Connect

%@ kaliti aniqlandi.
Обнаружен ключ %1.
%1 key recognized.

Kalit xizmatini tanlang
Выберите сервис ключа
Choose the service of the key

Bu %@ admin kaliti. Savollar uçun oddiy API kalit kerak.
Это админ-ключ %1. Для вопросов нужен обычный API-ключ.
This is a %1 admin key. Questions need a regular API key.

Bu obuna tokeni. Savollar uçun API kalit kerak.
Это токен подписки. Для вопросов нужен API-ключ.
This is a subscription token. Questions need an API key.

Kalit tanilmadi. Uni böş joysiz, töliq kiritiş kerak.
Ключ не распознан. Введите его целиком, без пробелов.
The key was not recognized. Enter all of it, without spaces.

Kalit oliş
Взять ключ
Get a key

Max, Ultra va Team obunasida oylik API mablaği bor. Uni claude.ai sozlamalarida yoqiş kerak.
В подписках Max, Ultra и Team есть ежемесячная сумма на API. Её нужно включить в настройках claude.ai.
Max, Ultra and Team plans include monthly API credit. It has to be claimed in the claude.ai settings.

ChatGPT obunasi API uçun amal qilmaydi. API hisobi alohida töldiriladi.
Подписка ChatGPT не действует для API. Счёт API пополняется отдельно.
A ChatGPT subscription does not cover the API. API credit is bought separately.

Bepul tarifi bor. Unda yuborilgan maʼlumotdan Google modellarini yaxşilaş uçun foydalaniladi.
Есть бесплатный тариф. На нём отправленные данные используются для улучшения моделей Google.
Has a free tier. On it, what is sent is used to improve Google’s models.

Savol
Вопрос
Question

Boşqa kalit kiritiş
Ввести другой ключ
Use another key

Qayta söraş
Спросить ещё раз
Ask again

%@, bir savol ≈ %@
%1, вопрос ≈ %2
%1, ≈ %2 a question

bir savol ≈ %@
вопрос ≈ %1
≈ %1 a question

≈ %@ · bu oy %@
≈ %1 · за месяц %2
≈ %1 · %2 this month

Kalit qöşiş…
Добавить ключ…
Add a key…

%@ kalitini öçiriş…
Удалить ключ %1…
Remove the %1 key…

%@ kaliti Keychainʼdan öçiriladi
Ключ %1 будет удалён из Связки ключей
The %1 key will be removed from the Keychain

Kalitni öçiriş
Удалить ключ
Remove Key

Kalit %@ hisobida amal qilişda davom etadi. Uni bekor qiliş hisob sahifasida bajariladi.
Ключ продолжит действовать в аккаунте %1. Отозвать его можно на странице аккаунта.
The key stays valid in the %1 account. It can be revoked on the account page.

%@ javob tayyorlamoqda
%1 готовит ответ
%1 is preparing the answer

%@ javob tayyorlamoqda, %@ soniya
%1 готовит ответ, %2 {2:секунда|секунды|секунд}
%1 is preparing the answer, %2 {2:second|seconds}

%@ xizmatiga %@ ta qator yuboriladi
В %1 будет отправлено %2 {2:строка|строки|строк}
%2 {2:row|rows} will be sent to %1

%@ ta yangi qator qöşildi. Yuborilmaydiganlarini belgidan çiqaring.
Добавлено новых строк: %1. Снимите отметку с того, что не нужно отправлять.
%1 new {1:row|rows} added. Deselect what should not be sent.

Papka va ilovalarning nomi, hajmi va sanasi yuboriladi. Fayl nomlari va mazmuni yuborilmaydi.
Отправляются названия, размеры и даты папок и приложений. Имена и содержимое файлов не отправляются.
Names, sizes and dates of folders and apps are sent. Names and contents of files are not.

Röyxat bilan köriş
Показать списком
Show as a list

Aynan matnini köriş
Показать точный текст
Show the exact text

Mac holatini qöşiş
Добавить состояние Mac
Add the state of the Mac

Disk röyxatlarini qöşiş
Добавить списки с диска
Add the lists from the disk

%@ tadan %@ tasi
%2 из %1
%2 of %1

Yuboriş
Отправить
Send

Papkalar hajmi
Размеры папок
Folder sizes

Mac holati
Состояние Mac
How the Mac is doing

Har savolga qöşiladigan yöriqnoma
Инструкция, которая добавляется к каждому вопросу
The instructions added to every question

Kalit Keychainʼda topilmadi. Uni qayta kiritiş kerak.
Ключа нет в Связке ключей. Введите его заново.
The key is not in the Keychain. Enter it again.

macOS kalitni Keychainʼga yozişga ruxsat bermadi.
macOS не разрешила записать ключ в Связку ключей.
macOS did not let the key be saved to the Keychain.

Yangi savol
Новый вопрос
New question

Keyingi savol
Следующий вопрос
Next question

Röyxatda yöq %@ ta element rejadan olib taşlandi.
Из плана убраны элементы, которых нет в списке: %1.
%1 {1:item that was|items that were} not on the list {1:was|were} left out of the plan.

Bajarildi
Сделано
Done

Yopildi
Закрыто
Closed

Töxtadi
Остановлен
Stopped

Bitta fayl
Один файл
One file

%@ fayl
Файл %1
%1 file

Yana %@ tasi, bexatar
Ещё %1, безопасно
%1 more, safe

Yana %@ tasi, körib çiqiladi
Ещё %1, нужно посмотреть
%1 more, need a look

Protsessor, xotira va batareya holati
Процессор, память и батарея
Processor, memory and battery

%@ bu kalitni qabul qilmadi. U eskirgan yoki öçirilgan bölişi mumkin.
%1 не принимает этот ключ. Возможно, он истёк или удалён.
%1 did not accept this key. It may have expired or been deleted.

%@ hisobida mablağ qolmagan. Hisobni töldiriş kerak.
На счёте %1 закончились средства. Счёт нужно пополнить.
The %1 account is out of credit. It needs a top-up.

%@ hisobida belgilangan xarajat çegarasiga yetildi.
Достигнут лимит расходов, заданный в аккаунте %1.
The spending limit set in the %1 account has been reached.

Savollar soni çegaradan oşdi. Bir daqiqadan keyin qayta urinib köring.
Превышено число вопросов. Повторите попытку через минуту.
Too many questions. Try again in a minute.

%@ ruxsat bermadi. Kalit huquqi yetarli emas yoki xizmat bu mamlakatda işlamaydi.
%1 отказывает в доступе. У ключа не хватает прав, или сервис не работает в этой стране.
%1 refused access. The key lacks permission or the service does not work in this country.

Bu model kalit uçun oçilmagan. Boşqa model tanlaş kerak.
Эта модель недоступна для ключа. Нужно выбрать другую.
This model is not available to the key. Another one must be chosen.

Kalit bitta workspaceʼga boğlanmagan. Aniq bir workspace uçun kalit kerak.
Ключ не привязан к одному workspace. Нужен ключ для конкретного workspace.
The key does not belong to one workspace. A key for a specific workspace is needed.

Yuborilayotgan röyxat juda uzun. Bir qismini belgidan çiqaring.
Список для отправки слишком длинный. Снимите часть отметок.
The list to send is too long. Deselect part of it.

%@ hozir band. Bir daqiqadan keyin qayta urinib köring.
%1 сейчас перегружен. Повторите попытку через минуту.
%1 is busy right now. Try again in a minute.

Internetga ulanib bölmadi.
Нет соединения с интернетом.
Could not reach the internet.

%@ javob bermadi. Qayta urinib köring.
%1 не ответил. Повторите попытку.
%1 did not answer. Try again.

%@ bu savolga javob bermadi. Savolni boşqaça yozib köring.
%1 не ответил на этот вопрос. Попробуйте сформулировать иначе.
%1 declined to answer this question. Try wording it differently.

Javob töliq kelmadi. Savolni aniqroq yozib köring.
Ответ пришёл не полностью. Попробуйте уточнить вопрос.
The answer did not arrive in full. Try a more precise question.

Javob buzilgan holda keldi. Qayta söraş alohida hisoblanadi.
Ответ пришёл повреждённым. Повторный вопрос оплачивается отдельно.
The answer arrived broken. Asking again is billed separately.

%@ xato qaytardi (%@).
%1 вернул ошибку (%2).
%1 returned an error (%2).

Eski suhbatlar
Старые чаты
Old chats

Yordamçi agentlar yozuvlari
Записи агентов-помощников
Helper agent logs

Vaqtinça fayllar
Временные файлы
Temporary files

Holat yozuvlari
Данные состояния
Saved state

Içki maʼlumoti: kiriş, yozişmalar, tarix
Внутренние данные: вход, переписка, история
Its own data: sign-ins, chats, history

Ilova öçirilgan, içki maʼlumotlari qolgan
Приложение удалено, внутренние данные остались
The app was removed, its own data is still here

faqat ilova bilan
только с программой
only with the app

Himoyalangan qismlari
Защищённые части
Protected parts

parol söraladi
нужен пароль
asks for the password

Öçiriş uçun macOS paroli kerak
Для удаления нужен пароль macOS
Deleting needs your macOS password

Faqat ilova bilan birga öçiriladi
Удаляется только вместе с программой
Deleted only together with the app

Keş va eski versiyalar
Кэш и старые версии
Caches and old versions

Modellar va muhitlar
Модели и среды
Models and environments

Eski versiya, yangisi mavjud
Старая версия, есть более новая
Old version, a newer one is here

Claude Code (Claude ilovasida)
Claude Code (в приложении Claude)
Claude Code (in the Claude app)

Claude Code (Cowork uçun)
Claude Code (для Cowork)
Claude Code (for Cowork)

Claude özgartirgan fayllarning avvalgi nusxalari, rewind uçun
Прежние копии файлов, которые менял Claude, для rewind
Earlier copies of files Claude changed, for rewind

Claude Code: fayllar tarixi
Claude Code: история файлов
Claude Code: file history

opencode özgarişlarni qaytariş uçun saqlagan nusxalar
Копии, по которым opencode отменяет изменения
Copies opencode keeps to undo changes

opencode: fayllar tarixi
opencode: история файлов
opencode: file history

Windsurf brauzeri
Браузер Windsurf
Windsurf browser

Codex uçun dasturlar, kerak bölganda qayta yuklanadi
Программы для Codex, при необходимости скачаются заново
Programs Codex uses, downloaded again when needed

Codex muhiti
Среда Codex
Codex environment

ModelScope modellari
Модели ModelScope
ModelScope models

Whisper modellari
Модели Whisper
Whisper models

%@ keşi
Кэш %1
%1 cache

%@ ta suhbat, qayta tiklab bölmaydi
%1 {1:чат|чата|чатов}, восстановить нельзя
%1 {1:chat|chats}, cannot be restored

%@ ta suhbatniki, suhbatlar saqlanadi
Из %1 {1:чата|чатов|чатов}, сами чаты останутся
From %1 {1:chat|chats}, the chats are kept

%@ ta suhbatniki, 3 kun işlatilmagan
Из %1 {1:чата|чатов|чатов}, не тронуты 3 дня
From %1 {1:chat|chats}, unused for 3 days

Içida repozitoriy bor, körib çiqing
Внутри репозиторий, проверьте
Has a repository inside, please check

Içida qoralamalar bor, körib çiqing
Внутри черновики, проверьте
Has drafts inside, please check

Kutubxona va yiğma, qoralamalar qoladi
Библиотеки и сборки, черновики останутся
Libraries and builds, the drafts stay

Suhbat davom etayotgan bölişi mumkin
Чат может ещё идти
The chat may still be going on

Boşqa %@ ta loyiha
Ещё %1 {1:проект|проекта|проектов}
%1 more {1:project|projects}

uy papkasi
домашняя папка
home folder

Claude Cowork muhiti
Среда Claude Cowork
Claude Cowork environment

Suhbatlar saqlanadi. Cowork oçilganda taxminan 2 GB qayta yuklanadi
Чаты сохраняются. При запуске Cowork скачается около 2 ГБ
Chats are kept. Opening Cowork downloads about 2 GB again

boşqa model ham şu fayllardan foydalanadi
эти файлы нужны и другой модели
another model needs these files too

Hammasi
Весь список
All

%@ %@
%1 %2
%1 %2

Köriş
Посмотреть
Take a look

Muzlatgiç
Морозилка
Freezer

Uzoq vaqt oçilmagan loyihalar siqiladi
Сжимаются проекты, которые давно не открывали
Compresses projects not opened for a long time

Bu papkada muzlatilgan loyihalar saqlanadi. Ularning asli diskda yöq. Papkalarni öçirmang.
В этой папке хранятся замороженные проекты. Оригиналов на диске нет. Не удаляйте эти папки.
Frozen projects are kept in this folder. The originals are not on the disk. Do not delete these folders.

Qaytariş: Cubeam → Muzlatgiç → Qaytariş. Cubeamʼsiz .aar fayl ikki marta bosib oçiladi.
Вернуть: Cubeam → Морозилка → Вернуть. Без Cubeam файл .aar открывается двойным щелчком.
To get one back: Cubeam → Freezer → Bring back. Without Cubeam, the .aar file opens with a double-click.

Yarim yildan beri tegilmagan
Не тронуты больше полугода
Untouched for half a year

Ikki oydan beri tegilmagan
Не тронуты больше двух месяцев
Untouched for two months

Içidagi fayllar allaqaçon siqilgan
Содержимое уже сжато
Its contents are already compressed

macOS tomonidan işlatiladi: %@
Используется macOS: %1
Used by macOS: %1

Git tarixi boşqa loyihaga kerak: %@
История git нужна другому проекту: %1
Its git history is needed by another project: %1

Boşqa joyda nusxasi bor: %@
Есть копия в другом месте: %1
There is a copy elsewhere: %1

iCloud bilan sinxronlanadi, boşqa qurilmalardan ham öçiriladi
Синхронизируется с iCloud, удалится и с других устройств
Synced with iCloud, it would be deleted from other devices too

Öqib bölmaydigan fayl bor: %@
Есть файл, который нельзя прочитать: %1
A file cannot be read: %1

Boşqa foydalanuvçining fayli bor: %@
Есть файл другого пользователя: %1
A file belongs to another user: %1

Siqib bölmaydigan fayl bor: %@
Есть файл, который нельзя сжать: %1
A file cannot be compressed: %1

Bir qismi boşqa diskda: %@
Часть лежит на другом диске: %1
Part of it is on another disk: %1

Bir qismi faqat iCloudʼda: %@
Часть есть только в iCloud: %1
Part of it is only in iCloud: %1

Tizim qulflagan fayl bor: %@
Есть файл, закрытый системой: %1
A file is locked by the system: %1

Diskda joy yetmadi
На диске не хватило места
Not enough room on the disk

Diskka yoziş mumkin emas
Запись на диск невозможна
The disk cannot be written to

Bu diskda Savat yöq
На этом диске нет Корзины
This disk has no Trash

macOS amalni bajara olmadi, xato %@
macOS не удалось выполнить действие, ошибка %1
macOS could not do this, error %1

Amal yakunlanmadi. Qayta urinib köring
Действие не завершено. Повторите попытку
It was not completed. Try again

Jarayon davomida özgargan, muzlatilmadi
Изменился во время процесса, не заморожен
It changed during the process and was not frozen

Muzdagi nusxa şikastlangan
Замороженная копия повреждена
The frozen copy is damaged

Nusxa aslidan farq qildi: %@
Копия отличается от оригинала: %1
The copy differs from the original: %1

Muzlatgiç band. Keyinroq qayta urinib köring
Морозилка занята. Попробуйте позже
The freezer is busy. Try again later

Töxtatildi
Остановлено
Stopped

Papkadagi loyiha muzdagi nusxadan farq qiladi. Nusxa saqlandi
Проект в папке отличается от замороженной копии. Копия сохранена
The project in the folder differs from the frozen copy. The copy was kept

Muzlatiş uçun loyihalar aniqlanmadi
Проектов для заморозки не обнаружено
No projects to freeze

5 MB dan katta loyiha papkalari tekşirildi
Проверены папки проектов больше 5 МБ
Project folders over 5 MB were checked

Uzoq vaqt oçilmagan loyihalar aniqlanadi
Поиск проектов, которые давно не открывали
Finds projects not opened for a long time

siqilganda %@
после сжатия %1
%1 when compressed

Muzlatiş uçun %@ böş joy kerak. Nusxa asli öçirilmasdan oldin yoziladi
Для заморозки нужно %1 свободного места. Копия записывается до удаления оригинала
Freezing needs %1 of free space. The copy is written before the original is removed

Muzlatiş
Заморозить
Freeze

%@ ta loyiha muzlatiladi
Будет заморожено проектов: %1
%1 {1:project|projects} will be frozen

Loyiha git tarixi va saqlanmagan işlari bilan bitta faylga siqiladi
Проект сжимается в один файл вместе с историей git и незаконченной работой
The project is compressed into one file with its git history and unfinished work

Nusxa asli bilan baytma-bayt soliştiriladi
Копия сверяется с оригиналом байт за байтом
The copy is compared with the original byte by byte

Mos kelsa, asli Savatga köçiriladi. Farq aniqlansa, asli saqlanadi
При совпадении оригинал перемещается в Корзину. При отличии он сохраняется
If they match, the original moves to the Trash. If they differ, it is kept

Muzladi
Заморожено
Frozen

Töxtatilmoqda
Останавливается
Stopping

%@ tadan %@-loyiha
Проект %2 из %1
Project %2 of %1

Siqilmoqda
Сжатие
Compressing

Asli bilan soliştirilmoqda
Сверка с оригиналом
Comparing with the original

Asli Savatga köçirilmoqda
Оригинал перемещается в Корзину
Moving the original to the Trash

Loyihalar muzlatilmadi
Проекты не заморожены
No projects were frozen

Muz tekşirilmoqda
Проверка льда
Checking the ice

%@ ta loyiha %@ dan %@ ga siqildi
%1 {1:проект сжат|проекта сжаты|проектов сжаты}: было %2, стало %3
%1 {1:project|projects} compressed from %2 to %3

Soliştiriş va keraksiz nusxani öçiriş
Сверить и удалить лишнюю копию
Compare and delete the extra copy

Yangi joyga saqlandi: %@
Сохранён в новом месте: %1
Saved in a new place: %1

Joyiga qaytarildi: %@
Возвращён на место: %1
Put back in its place: %1

Eski joyida şu nomli papka mavjud
На старом месте есть папка с этим именем
A folder of that name stands in its old place

Soliştirilmoqda
Сверяется
Comparing

Eritilmoqda
Оттаивает
Thawing

Muzda: %@
Во льду: %1
On ice: %1

Qaytariş
Вернуть
Bring back

Fayl yöli juda uzun: %@
Слишком длинный путь к файлу: %1
The path to a file is too long: %1

Faylning ruxsatlari uni qayta yaratişga yöl qöymaydi: %@
Права файла не дают создать его заново: %1
The permissions of a file do not let it be made anew: %1

Asl papka Savatda qoldi. Uni Finderʼda joyiga qaytariş kerak
Оригинал остался в Корзине. Его нужно вернуть на место в Finder
The original is still in the Trash. It must be put back in Finder

Muzlatiş yakunlanmadi
Заморозка не завершена
Freezing did not finish

Disk tarixi
История диска
Disk history

Ilovalar kunlar davomida egallagan joy
Место, занятое приложениями по дням
Space taken up by apps, day by day

Oxirgi 30 kun fayllar sanasi böyiça tiklanadi. Keyin disk hajmi kuniga bir marta ölçanadi
Последние 30 дней восстанавливаются по датам файлов. Затем объём диска измеряется раз в день
The last 30 days are restored from file dates. After that the disk is measured once a day

Disk tölişi haqida xabar
Уведомления о заполнении диска
Notify before the disk is full

Yakşanba kuni
В воскресенье
On Sunday

Duşanba kuni
В понедельник
On Monday

Seşanba kuni
Во вторник
On Tuesday

Çorşanba kuni
В среду
On Wednesday

Payşanba kuni
В четверг
On Thursday

Juma kuni
В пятницу
On Friday

Şanba kuni
В субботу
On Saturday

%@ kuni
%1
On %1

bugun, %@
сегодня, %1
today, %1

yakşanba
воскресенье
Sunday

duşanba
понедельник
Monday

seşanba
вторник
Tuesday

çorşanba
среда
Wednesday

payşanba
четверг
Thursday

juma
пятница
Friday

şanba
суббота
Saturday

iPhone nusxalari
Копии iPhone
iPhone backups

Fotolar
Фото
Photos

Mail
Почта
Mail

Messages
Сообщения
Messages

Xotiraga siğmagani
Файл подкачки
Didn’t fit in memory

Kiçik fayllar
Мелкие файлы
Small files

AI agentlar oçgan nusxalar
Копии проектов, созданные ИИ-агентами
Copies made by AI agents

Xotiradan diskka köçirilgan qism
Перенесено из памяти на диск
Moved from memory to the disk

Bir neça nusxa uçun umumiy joy
Общее место нескольких копий
Space shared by several copies

Yangilanişlar, xizmat fayllari va himoyalangan papkalar
Обновления, служебные файлы и защищённые папки
Updates, service files and protected folders

Har biri 20 MB dan kiçik özgarişlar
Изменения меньше 20 МБ каждое
Changes smaller than 20 MB each

Aniqlanmagan
Не определено
Unidentified

Faqat böş joyda körindi, egasi aniqlanmadi
Видно только по свободному месту, владелец не определён
Seen only in the free space, owner not identified

%@ %@ %@ yozgan
%1 записано %3: %2
%1 %2 wrote %3

%@ %@ %@ joy egalladi
%1 занято %3: %2
%1 %2 took up %3

%@ %@ qöşildi: %@
%1 прибавилось %2: %3
%1 %2 was added: %3

Oxirgi %@ kunda %@ qöşildi: %@
За {1:последний|последние|последние} %1 {1:день|дня|дней} +%2: %3
In the last %1 {1:day|days} %2 was added: %3

%@ %@ qöşildi, turli joylarga
%1 прибавилось %2, в разных местах
%1 %2 was added, in different places

Oxirgi %@ kunda %@ qöşildi, turli joylarga
За {1:последний|последние|последние} %1 {1:день|дня|дней} +%2, в разных местах
In the last %1 {1:day|days} %2 was added, in different places

Oxirgi kunlarda disk sezilarli tölmadi
В последние дни диск заметно не заполнялся
The disk has not filled up noticeably in recent days

Hamma kunlar
Все дни
All days

Bu kuni katta özgariş aniqlanmadi
В этот день больших изменений не обнаружено
No big changes on this day

eng köpi %@ kuni
больше всего %1
most on %1

%@gaça tiklangan
до %1 восстановлено
restored up to %1

%@gaça bölgan maʼlumot fayllar sanasi böyiça tiklangan. Öçirilgan fayllar hisobga olinmagan
Данные до %1 восстановлены по датам файлов. Удалённые файлы не учтены
Data before %1 is restored from file dates. Deleted files are not counted

Bugungi holat ölçanmoqda
Измерение за сегодня
Measuring today

Diskning oxirgi %@ kuni
{1:Последний|Последние|Последние} %1 {1:день|дня|дней} диска
The disk’s last %1 {1:day|days}

Disk tarixini yoziş
Вести историю диска
Keep the disk history

Disk tölişiga ikki hafta qolganda yuboriladi
Приходит, когда до заполнения остаётся две недели
Sent when the disk is two weeks from full

Disk hajmi kuniga bir marta ölçanadi. Maʼlumot faqat şu Macʼda saqlanadi
Диск измеряется раз в день. Данные хранятся только на этом Mac
The disk is measured once a day. The data is kept on this Mac only

Fikr
Отзыв
Feedback

Fikr bildiriş
Оставить отзыв
Send feedback

Cubeam bilan tanişiş
Знакомство с Cubeam
Welcome to Cubeam

Fikr bildiriş…
Оставить отзыв…
Send Feedback…

Fikringizni yozing
Напишите отзыв
Write your feedback

Xato
Ошибка
Bug

Taklif
Идея
Idea

Masalan: tekşiriş yarmida töxtab qoldi
Например: проверка остановилась на середине
For example: the scan stopped halfway

Masalan: har hafta avtomatik tekşirilsa, yaxşi bölardi
Например: хорошо бы проверять автоматически раз в неделю
For example: a weekly automatic scan would be nice

Masalan: töliq disk ruxsati nima uçun kerak?
Например: зачем нужен полный доступ к диску?
For example: why is full disk access needed?

Xabar matni
Текст сообщения
Message text

Bu qatorlarsiz yuboriş
Отправить без этих строк
Send without these lines

Bu qatorlarni qöşiş
Добавить эти строки
Add these lines

Bölim: %@
Раздел: %1
Section: %1

Kub harakati: %@ kadr/s, eng uzun töxtaş %@ ms
Движение куба: %1 кадр/с, самая долгая пауза %2 мс
Cube motion: %1 fps, longest pause %2 ms

Texnik maʼlumot qöşilsin
Приложить технические данные
Include technical details

Töliq disk ruxsati bor
Полный доступ к диску есть
Has full disk access

Töliq disk ruxsati aniqlanmadi
Полный доступ к диску: не удалось определить
Full disk access could not be determined

Fikringiz qabul qilindi
Отзыв принят
Your feedback was received

Rahmat. Javob oliş uçun Telegramda davom eting. Şunda ismingiz körinadi.
Спасибо. Чтобы получить ответ, продолжите в Telegram. При этом будет видно ваше имя.
Thank you. To get an answer, continue in Telegram. Your name will be seen then.

Matn yetib bordi, rasm yuborilmadi.
Текст доставлен, изображение не отправлено.
The text has arrived, the picture was not sent.

Rasmni qayta yuboriş
Отправить ещё раз
Send again

Qöşiş
Добавить
Add

Rasm qöşiş…
Добавить изображение…
Add a picture…

Rasmni bu oynaga taşlaş yoki nusxasini ⌘V bilan qöyiş ham mumkin
Изображение можно также перетащить в это окно или вставить через ⌘V
A picture can also be dropped on this window or pasted with ⌘V

Cubeam oynasini rasmga oliş
Снимок окна Cubeam
Capture Cubeam window

Faqat Cubeam oynasi olinadi, ekrandagi boşqa narsalar tuşmaydi
Снимается только окно Cubeam, остальное на экране не попадает
Only the Cubeam window is taken, nothing else on the screen

Rasmda şaxsiy fayl nomlari körinişi mumkin.
На изображении могут быть видны имена личных файлов.
Names of personal files may be seen in the picture.

Bu fayl rasm sifatida oçilmadi.
Файл не открывается как изображение.
The file could not be opened as a picture.

Köpi bilan 3 ta rasm qöşiladi.
Можно добавить не более 3 изображений.
Up to 3 pictures can be added.

Rasmni olib taşlaş
Убрать изображение
Remove the picture

Kattalaştiriş
Увеличить
Enlarge

Rasmni kattalaştiriş
Увеличить изображение
Enlarge the picture

Xabar Cubeam muallifiga yuboriladi
Сообщение отправляется автору Cubeam
The message goes to the author of Cubeam

Ismingiz va fayl nomlari qöşilmaydi.
Ваше имя и имена файлов не добавляются.
Your name and file names are not added.

Bu tarmoqdan xabar qabul qilinmaydi.
Сообщения из этой сети не принимаются.
Messages from this network are not accepted.

Matn %@ belgiga uzun. Qisqartiriş kerak.
Текст длиннее на %1 {1:символ|символа|символов}. Его нужно сократить.
The text is %1 {1:character|characters} too long.

Internetga ulanib bölmadi. Keyinroq qayta urinib köring.
Нет соединения с интернетом. Повторите попытку позже.
Could not reach the internet. Try again later.

Xabar yuborilmadi. Bir daqiqadan keyin qayta urinib köring.
Сообщение не отправлено. Повторите попытку через минуту.
The message was not sent. Try again in a minute.

Cubeamʼni yaxşilaş uçun kuniga bir marta ommaviy ilovalar va ularning papkalari, Mac holati va tozalaş natijasi haqida maʼlumot yuboriladi. Ismingiz, fayl va loyiha nomlari yuborilmaydi.
Чтобы улучшать Cubeam, раз в день отправляются сведения об общедоступных приложениях и их папках, состоянии Mac и результате очистки. Ваше имя, имена файлов и проектов не отправляются.
To improve Cubeam, data about publicly available apps and their folders, the state of the Mac and the result of cleaning is sent once a day. Your name and the names of files and projects are not sent.

Yuborilgani öçirilmaydi.
Отправленное не удаляется.
What is sent is not deleted.

Maxfiylik siyosati
Политика конфиденциальности
Privacy policy

Anonim maʼlumot yuboriş
Отправка анонимных данных
Send anonymous data

Mac holati
Состояние Mac
State of the Mac

Rad etiş
Отказать
Decline

Yuboriladigan maʼlumot
Отправляемые данные
Data to be sent

Şu Macʼdan. Bundan boşqa heç narsa yuborilmaydi.
С этого Mac. Больше ничего не отправляется.
From this Mac. Nothing else is sent.

Hisoblanmoqda
Идёт подсчёт
Calculating

Yana %@ ta ilova
Ещё %1 {1:приложение|приложения|приложений}
%1 more {1:app|apps}

%@ ta papka
%1 {1:папка|папки|папок}
%1 {1:folder|folders}

Faqat soni yuboriladi
Отправляется только число
Only the count is sent

Ommaviy röyxatda yöq ilovalar
Приложения не из общего списка
Apps not on the public list

Egasi yoki nomi noaniq papkalar
Папки без ясного владельца или имени
Folders with an unclear owner or name

Cubeam topgan joy
Место, найденное Cubeam
Space found by Cubeam

Tozalaşdan keyin
После очистки
After a clean-up

Böşagan joy
Освобождено
Space freed

Öçmay qolgani va sababi
Не удалено, с причиной
Not erased, with the reason

Model
Модель
Model

Çip
Чип
Chip

Diskda böş
Свободно на диске
Free on the disk

Allaqaçon öçirilgan
Уже удалено
Already erased

Tekşiruvdan keyin özgargan
Изменилось после проверки
Changed after the check

Ilova oçiq
Приложение открыто
The app is open

Ilova yopilmadi
Приложение не закрылось
The app did not close

Himoyalangan joydan olingan
Взято из защищённого места
Taken from a protected place

Boşqa sabab
Другая причина
Another reason

Öçirilsa, yangi maʼlumot yuborilmaydi. Avval yuborilgani saqlanib qoladi
Если выключить, новые данные не отправляются. Отправленные ранее сохраняются
When off, no new data is sent. What was sent before is kept

Telegramda davom etiş
Продолжить в Telegram
Continue in Telegram

Yuborilmoqda
Отправляется
Sending

Diskni keraksiz fayllardan tozalaş
Очистка диска от лишних файлов
Clear your disk of junk files

Fayllar mazmuni heç qayerga yuborilmaydi
Содержимое файлов никуда не отправляется
What is in your files is never sent anywhere

AIʼga savol, papka va ilova nomi, hajmi, sanasi va Mac yuklamasi boradi
ИИ получает вопрос, названия папок и программ, размеры, даты и нагрузку Mac
The AI gets the question, folder and app names, sizes, dates and the load of the Mac

Menyu qatoridagi panel
Панель в строке меню
Panel in the menu bar

Mac holatini körsatadi, oyna yopilsa ham qoladi
Показывает состояние Mac и остаётся, когда окно закрыто
Shows how the Mac is doing, also when the window is closed

Cubeamʼni Macʼdan öçiriş
Удалить Cubeam с Mac
Uninstall Cubeam

Öçiriş…
Удалить…
Uninstall…

Dastur yopiladi va Savatga köçadi. Savat böşatilgaç, Macʼda Cubeam fayllari qolmaydi.
Программа закроется и переместится в Корзину. После её очистки файлов Cubeam на Mac не останется.
The app closes and moves to the Trash. Once the Trash is emptied, no Cubeam files are left on the Mac.

Öçiriladi
Будет удалено
Goes away

Sozlamalar va yiğilgan maʼlumot
Настройки и собранные данные
Settings and collected data

Disk tarixi, tarmoqlar, röyxatlar
История диска, сети, списки
Disk history, networks, lists

Yordamçi kaliti
Ключ помощника
Assistant key

Darhol öçadi: %@
Удаляется сразу: %1
Deleted at once: %1

Worktreeʼlarni qaytariş
Возврат worktree
Bringing back worktrees

Cubeam öçirgan %@ ta worktreeʼni qaytarib bölmay qoladi
Удалённые Cubeam worktree вернуть будет нельзя: %1
%1 {1:worktree|worktrees} removed by Cubeam can no longer be brought back

Qoladi
Останется
Stays

%@ ta muzlatilgan loyiha
%1 {1:замороженный проект|замороженных проекта|замороженных проектов}
%1 frozen {1:project|projects}

“%@” papkasida. Cubeamʼsiz ham oçiladi
В папке «%1». Открываются и без Cubeam
In the “%1” folder. They open without Cubeam too

Avval tozalangan fayllar
Файлы от прошлых очисток
Files from earlier clean-ups

Savatda turibdi
Лежат в Корзине
In the Trash

Telefonni tiklaşda kerak böladi
Нужны для восстановления телефона
Needed to restore the phone

%@ nusxasi, %@
Копия %1, %2
%1 backup, %2

%@ nusxasi, %@. Eng yangisi
Копия %1, %2. Самая новая
%1 backup, %2. The latest one

Vaqtinça fayllar keyinroq yana yiğiladi
Временные файлы со временем накопятся снова
Temporary files build up again over time

Şundan %@ vaqtinça fayl, ular keyinroq yana yiğiladi
Из них %1 временных файлов, они накопятся снова
Of this, %1 is temporary files, which build up again over time

Yuborilgan anonim maʼlumot
Отправленные анонимные данные
Anonymous data already sent

Serverda, ismsiz
На сервере, без имени
On the server, without a name

Ruxsat beriş
Разрешить
Allow

Savatdagi %@ hali öçirilmagan
%1 в Корзине ещё не удалено
%1 in the Trash is not deleted yet

Qayta uriniş
Попробовать снова
Try again

%@ tanlangan
выбрано %1
%1 selected

Keraksiz fayllar aniqlanmadi
Лишних файлов не обнаружено
No junk files found

bugun %@ da tekşirilgan
проверено сегодня в %1
scanned today at %1

keça %@ da tekşirilgan
проверено вчера в %1
scanned yesterday at %1

%@, %@ da tekşirilgan
проверено %1 в %2
scanned %1 at %2

Kattasi oldin
Сначала крупные
Largest first

Kiçigi oldin
Сначала мелкие
Smallest first

Eskisi oldin
Сначала старые
Oldest first

Yangisi oldin
Сначала новые
Newest first

Nomi böyiça
По имени
By name

Nomi böyiça, oxiridan
По имени, с конца
By name, reversed

Suratlar
Картинки
Pictures

Musiqa va ovoz
Музыка и звук
Music and sound

Arxivlar
Архивы
Archives

Örnatiş fayllari va disk obrazlari
Установщики и образы дисков
Installers and disk images

Ilovalar va virtual kompyuterlar
Приложения и виртуальные машины
Apps and virtual machines

Oçmasdan köriş
Просмотреть
Quick Look

Oçmasdan köriş (böş joy tugmasi)
Просмотреть (пробел)
Quick Look (space bar)

Belgilaş
Отметить
Tick

Yölini nusxalaş
Скопировать путь
Copy path

Qoldiqlarni yaşiriş
Скрыть остатки
Hide leftovers

qoladi
останется
stays

%@ ta ilova Savatga köçiriladi
Будет перемещено в Корзину приложений: %1
%1 {1:app|apps} will move to the Trash

%@ öçirildi
%1 удалено
%1 uninstalled

%@ ta ilova öçirildi
Удалено приложений: %1
%1 apps uninstalled

Öçiriş
Удалить
Uninstall

Ilovada saqlangan maʼlumotlar
Данные, сохранённые в приложении
Data saved in the app

Ilova sozlamalari
Настройки приложения
App settings

Iş yozuvlari
Записи о работе
Activity logs

Özi işga tuşadigan qismi
Часть, которая запускается сама
Part that starts by itself

Ilovaning öz qismlari
Части самой программы
Parts of the app itself

Içida qayta tiklab bölmaydigan fayllar bor
Внутри есть файлы, которые нельзя восстановить
Contains files that cannot be restored

Ilovaning özi
Само приложение
The app itself

Tekşiruv yakunlanmagan
Проверка не завершена
Scan not finished

Namunalar:
Примеры:
Examples:

Sozlamalar…
Настройки…
Settings…

Bölimlar
Разделы
Sections

Menyu qatori
Строка меню
Menu bar

Berilgan
Есть
Granted

Mac kabi
Как на Mac
Same as Mac

Yoruğ
Светлый
Light

Qoronği
Тёмный
Dark

Töliq disk ruxsati
Полный доступ к диску
Full disk access

Tozalaş samarali bölişi uçun diskka töliq ruxsat kerak
Для полной очистки нужен полный доступ к диску
A full clean-up needs full disk access

Kalitni öçiriş…
Удалить ключ…
Delete the key…

Murakkab savollar uçun %@ kaliti kerak
Для сложных вопросов нужен ключ %1
Complex questions need a %1 key

Hozirça faqat %@ kaliti qabul qilinadi.
Пока принимается только ключ %1.
For now only a %1 key is accepted.

%@ vaqtinça işlatilmaydi
%1 временно не используется
%1 is not used for now

Vaqtinça işlatilmaydi
Временно не используется
Not used for now

Kalit Macʼda qoladi, savollar yuborilmaydi
Ключ остаётся на Mac, вопросы не отправляются
The key stays on the Mac, no questions are sent

Keyingi bölim:
Следующий раздел:
Next section:

Nomi, turi, hajmi yoki sanasi böyiça qidiriş mumkin
Поиск по имени, типу, размеру или дате
Search by name, kind, size or date

Harorat
Температура
Temperature

Yangilanişni tekşiriş
Проверить обновления
Check for updates

Kalit uçun haq provayderning özida tölanadi
Ключ оплачивается у самого провайдера
The key is paid for at the provider

Kalitlar faqat şu Macʼda saqlanadi
Ключи хранятся только на этом Mac
Keys stay on this Mac only

Disk nega töldi?
Почему диск заполнен?
Why is the disk full?

Asosiy
Основные
General

Murakkab savollar uçun kerak
Нужен для сложных вопросов
Needed for harder questions

bir savol narxi
цена вопроса
per question

Kalitni kiritiş
Ввести ключ
Enter the key

Kalit faqat şu Macʼda saqlanadi
Ключ хранится только на этом Mac
The key is kept on this Mac only

Max obunasida bor
Входит в Max
Included with Max

Alohida tölanadi
Отдельная оплата
Paid separately

Bepul tarifi bor
Есть бесплатный тариф
Has a free tier

Tahrir
Правка
Edit

Avtotöldiriş
Автозаполнение
AutoFill

Kontakt…
Контакт…
Contact…

Parollar…
Пароли…
Passwords…

Bank kartasi…
Кредитная карта…
Credit Card…

Emoji va belgilar
Эмодзи и символы
Emoji & Symbols

Aytib yozdiriş…
Начать диктовку…
Start Dictation…

Aytib yozdirişni töxtatiş
Остановить диктовку
Stop Dictation

Köriniş
Вид
View

Oyna
Окно
Window

Yordam
Справка
Help

Butun ekranga yoyiş
Перейти в полноэкранный режим
Enter Full Screen

Butun ekrandan çiqiş
Выйти из полноэкранного режима
Exit Full Screen

Hamma oynani yiğiştiriş
Убрать все окна в Dock
Minimize All

Hamma oynani kattalaştiriş
Изменить масштаб всех окон
Zoom All

Oldinga terib çiqiş
Разместить на переднем плане
Arrange in Front

Ekranni töldiriş
Заполнить
Fill

Ekran ortasiga
Поместить в центре
Center

Joyi va ölçami
Переместить и изменить размер
Move & Resize

Butun ekranda yonma-yon
Плитка на весь экран
Full Screen Tile

Oldingi ölçamga qaytariş
Вернуть к предыдущему размеру
Return to Previous Size

Ekranning yarmi
По краям
Halves

Oynalarni joylaş
Расставить
Arrange

Çapda
Слева
Left

Öngda
Справа
Right

Tepada
Вверху
Top

Pastda
Внизу
Bottom

Tepada çapda
Вверху слева
Top Left

Tepada öngda
Вверху справа
Top Right

Pastda çapda
Внизу слева
Bottom Left

Pastda öngda
Внизу справа
Bottom Right

Çapda va öngda
Слева и справа
Left & Right

Öngda va çapda
Справа и слева
Right & Left

Tepada va pastda
Вверху и внизу
Top & Bottom

Pastda va tepada
Внизу и вверху
Bottom & Top

Çapda va çoraklarda
Слева и по углам
Left & Quarters

Öngda va çoraklarda
Справа и по углам
Right & Quarters

Tepada va çoraklarda
Вверху и по углам
Top & Quarters

Pastda va çoraklarda
Внизу и по углам
Bottom & Quarters

Ekranning çap tomoni
Слева на экране
Left of Screen

Ekranning öng tomoni
Справа на экране
Right of Screen

Yonidagi oynani almaştiriş
Заменить окно-плитку
Replace Tiled Window

Oynani yonma-yonlikdan çiqariş
Удалить окно с переднего плана
Remove Window from Set

Cubeam haqida
О приложении «Cubeam»
About Cubeam

Cubeamʼni yaşiriş
Скрыть Cubeam
Hide Cubeam

Boşqalarini yaşiriş
Скрыть остальные
Hide Others

Hammasini körsatiş
Показать все
Show All

Cubeamʼdan çiqiş
Завершить Cubeam
Quit Cubeam

Ortga qaytariş
Отменить
Undo

Qayta bajariş
Повторить
Redo

Qirqib oliş
Вырезать
Cut

Qöyiş
Вставить
Paste

Belgilanganni öçiriş
Удалить
Delete

Oynani yopiş
Закрыть окно
Close Window

Oynani yiğiştiriş
Убрать в Dock
Minimize

Oynani kattalaştiriş
Изменить масштаб
Zoom

Hammasini oldinga çiqariş
Все окна — на передний план
Bring All to Front

Xizmatlar
Службы
Services

Ekranning çoragi
По углам
Quarters

Çoraklarda
По углам
Quarters

Hamma oynani yopiş
Закрыть все
Close All

Savatdan öçirilmoqda
Удаление из Корзины
Erasing from the Trash

%@ tadan %@ tasi öçirildi
Удалено %2 из %1
%2 of %1 deleted

Hozir: %@
Сейчас: %1
Now: %1

Joriy fayldan keyin töxtatiladi
Остановится после текущего файла
Stops after the current file

Töxtatildi. %@ ta fayl Savatda qoldi
Остановлено. В Корзине осталось файлов: %1
Stopped. %1 {1:file|files} left in the Trash

Böş joy %@ dan %@ ga yetdi
Свободно %2, было %1
Free space went from %1 to %2

Jarayon davom etmoqda
Процесс продолжается
Still in progress

Tugatib çiqilsa, fon rejimida oxiriga yetkaziladi
При выходе с завершением процесс закончится в фоновом режиме
If you finish and quit, it completes in the background

Tugatib çiqiş
Закончить и выйти
Finish and Quit

Töxtatib çiqiş
Остановить и выйти
Stop and Quit

Töxtatildi. %@ ta fayl öçirilmadi
Остановлено. Не удалено файлов: %1
Stopped. %1 {1:file|files} not deleted

Tanlangan fayllardan %@ tasi öçirilgan yoki özgargan
Из выбранных файлов удалено или изменено: %1
%1 of the selected files {1:is|are} gone or changed

%@ tadan %@ tasi tozalandi
Очищено %2 из %1
%2 of %1 cleaned up

%@ ta fayl joyiga qaytarildi
Возвращено на место файлов: %1
%1 {1:file was|files were} put back

%@ tasi Savatda qoldi. Örnida yangi fayl bor
Осталось в Корзине: %1. На их месте уже есть новые файлы
%1 stayed in the Trash. New files are in {1:its|their} place

%@ tasi himoyalangan joydan olingan. Finderʼda Savatdan avvalgi papkasiga sudrab qaytariş kerak
Взято из защищённого места: %1. Верните через Finder, перетащив из Корзины в прежнюю папку
%1 came from a protected place. In Finder, drag {1:it|them} from the Trash back to the old folder

%@ tasi himoyalangan joydan olingan. Finderʼda avvalgi papkasiga sudrab qaytarilsa, xizmat Mac qayta yoqilganda işlaydi
Взято из защищённого места: %1. Верните через Finder в прежнюю папку, служба заработает после перезагрузки Mac
%1 came from a protected place. In Finder, drag {1:it|them} back to the old folder, and the service starts when the Mac restarts

Fondagi xizmati hali işlayapti. Mac qayta yoqilganda töxtaydi
Фоновая служба ещё работает. Она остановится после перезагрузки Mac
Its background service is still running. It stops when the Mac restarts

Fondagi xizmati hali işlayapti. Savat böşatilib, Mac qayta yoqilsa, töxtaydi
Фоновая служба ещё работает. Она остановится, если очистить Корзину и перезагрузить Mac
Its background service is still running. It stops once the Trash is emptied and the Mac restarts

%@ tasining bir qismi öçirilgan, şuning uçun qaytarilmadi. Kerak bölganda qayta yaratiladi
Не возвращено, потому что часть уже удалена: %1. При необходимости создаётся заново
%1 {1:was|were} partly erased already, so {1:it was|they were} not put back. Made again when needed

Bir qismi öçirilgan. Kerak bölganda qayta yaratiladi
Часть уже удалена. При необходимости создаётся заново
Partly erased already. Made again when needed

Savatda yöq edi, qaytmadi: %@
Не было в Корзине, не вернулось: %1
Not in the Trash any more, so not put back: %1

Savatda yana bir nusxasi qoldi: %@
В Корзине осталась ещё одна копия: %1
One more copy stayed in the Trash: %1

Fayllari joyida, lekin git tanimaydi: %@
Файлы на месте, но git их не узнаёт: %1
The files are in place, but git does not know them: %1

%@. %@
%1. %2
%1. %2

%@ tasi qaytarilmadi, Savatda qoldi
Не возвращено: %1. Осталось в Корзине
%1 could not be put back and stayed in the Trash

Örnida yangi fayl bor
На этом месте уже есть новый файл
A new file is in its place

%@ keraksiz fayl
%1 лишних файлов
%1 of junk files

Hozirça %@ keraksiz fayl
Пока %1 лишних файлов
%1 of junk files so far

Qoldiq fayllari aniqlanmoqda
Определяются остаточные файлы
Looking for leftover files

%@ kundan beri tekşirilmagan
Без проверки %1 {1:день|дня|дней}
Not scanned for %1 {1:day|days}

Bugun tekşirilgan
Сегодня уже проверено
Scanned today

Oxirgi natija
Прошлый результат
Last results

%@ Savatga köçirildi
Перемещено в Корзину: %1
%1 moved to the Trash

Savatda
в Корзине
in the Trash

toza
чисто
clean

%@ qoladi
остаётся %1
%1 stays

%@ qoladi. %@
Остаётся %1. %2
%1 stays. %2

%@ qoldi
Осталось %1
%1 was kept

Loyiha, hujjat va kalitlar
Проекты, документы и ключи
Projects, documents and keys

Boşqa ilovaga ham kerak bölişi mumkin
Может быть нужно другой программе
Another app may need it

Içida hisobga kiriş maʼlumoti bor
Внутри есть данные для входа в аккаунт
Holds account sign-in data

Içida tayyor reliz bor
Внутри есть готовый релиз
Holds a finished release

Içida saqlangan fayl bor
Внутри есть сохранённый файл
Holds a saved file

Içida saqlanmagan sahna nusxasi bor
Внутри есть копия несохранённой сцены
Holds a copy of an unsaved scene

Içini töliq tekşirib bölmadi
Не удалось проверить всё содержимое
Could not be checked completely

Içida hujjat yoki saqlanmagan fayl bölişi mumkin
Внутри может быть документ или несохранённый файл
May hold a document or an unsaved file

Vazifasi aniqlanmagan fayllar
Неопознанные файлы
Files of unknown purpose

Umumiy fayllar
Общие файлы
Shared files

Köçirilmagan qoldiqlar
Не перемещённые остатки
Leftovers that were not moved

Sizniki bölişi mumkin bölgan fayllar
Файлы, которые могут быть вашими
Files that may be yours

Sizniki bölişi mumkin
Могут быть вашими
May be yours

Ilova öçirilgan, sizniki bölişi mumkin bölgan fayllar qolgan
Приложение удалено, остались файлы, которые могут быть вашими
The app is gone, files that may be yours are left

Tekşirilgan joylarda heç narsa qolmadi
В проверенных местах ничего не осталось
Nothing is left in the places checked

%@ ta fayl qoldi, %@
Осталось файлов: %1, %2
%1 {1:file|files} left, %2

%@ ta loyiha
%1 {1:проект|проекта|проектов}
%1 {1:project|projects}

macOS bu joyni hali böş deb hisoblamayapti
macOS пока не считает это место свободным
macOS does not count this space as free yet

Böş joy macOS hisobida hali özgarmadi
В расчёте macOS свободное место пока не изменилось
macOS does not report more free space yet

%@ joyni macOS nusxasi egallab turibdi. Nusxa keyinroq avtomatik öçiriladi
%1 занимает снимок macOS. Позже он удалится автоматически
A macOS snapshot still takes %1. It is removed automatically later

%@ joyni disk nusxasi egallab turibdi. Joy nusxa öçirilganda böşaydi
%1 занимает снимок диска. Место освободится после его удаления
A disk snapshot still takes %1. The space comes free once it is deleted

macOS nusxalari
Снимки macOS
macOS snapshots

Disk nusxalari
Снимки диска
Disk snapshots

%@ ta, %@
%1, %2
%1, %2

%@ ta, eng yangisi %@
%1, последний %2
%1, the latest %2

bugun %@
сегодня в %1
today at %1

keça %@
вчера в %1
yesterday at %1

Finderʼda %@ körsatiladi: yana %@ joyni macOS kerak bölganda özi böşatadi
В Finder показано %1: ещё %2 macOS освободит сама, когда понадобится
Finder shows %1: macOS frees %2 more by itself when needed

Nusxada diskning oldingi holati saqlanadi. Undagi faylning joyi nusxa öçirilganda böşaydi.
Снимок хранит прежнее состояние диска. Место удалённого файла освободится, когда снимок будет удалён.
A snapshot keeps an earlier state of the disk. The space of a deleted file comes free when the snapshot is removed.

Öçirilgan fayllarning %@ qismi hali nusxada.
Из удалённых файлов в снимках остаётся %1.
%1 of the deleted files are still in snapshots.

Nusxalar odatda bir kun içida avtomatik öçiriladi.
Снимки обычно удаляются автоматически в течение дня.
Snapshots are usually removed automatically within a day.

Umumiy hajmi macOS tomonidan maʼlum qilinmaydi.
Общий размер macOS не сообщает.
macOS does not report their total size.

Joyni böşatiş
Освободить место
Free the space

Butunlay öçiriş
Удалить навсегда
Delete for good

%@ ta bölim tekşirilmoqda
{1:Проверяется|Проверяются|Проверяется} %1 {1:раздел|раздела|разделов}
Checking %1 {1:section|sections}

%@ ta bölimdan %@ tasi tekşirildi
Проверено %2 из %1 {1:раздела|разделов|разделов}
%2 of %1 {1:section|sections} checked

%@ ölçandi
Измерено %1
%1 measured

ölçanmoqda
измеряется
measuring

Fayllar qolmadi
Файлов не осталось
No files left

Sababi
По причине
By reason

Turi
По виду
By kind

Eskiligi
По давности
By age

Nomi
Название
Name

Oçilgan
Открывали
Opened

Işlatilgan
Использовали
Used

Hajmi
Размер
Size

“%@” topilmadi
«%1» не найдено
“%1” was not found

Hozir oçiq ilovalar
Открытые программы
Apps open now

Avval ilovani yoping
Сначала закройте программу
Close the app first

Qolgani
Остальное
The rest

Işi tugamagan yoki yaqinda oçilgan
Работа не закончена или открывали недавно
Unfinished or opened recently

Içida iş maʼlumotlari bölişi mumkin
Внутри могут быть рабочие данные
There may be work data inside

Bir yil içida oçilgan
Открывали за последний год
Opened within a year

Bir yildan beri oçilmagan
Не открывали больше года
Not opened for a year

Şu oyda
За этот месяц
This month

Bir oydan eski
Старше месяца
Older than a month

Yarim yildan eski
Старше полугода
Older than half a year

Bir yildan eski
Старше года
Older than a year

Sanasi nomaʼlum
Дата неизвестна
Date unknown

Muzda
Во льду
On ice

muzda
во льду
on ice

qolmadi
не осталось
none left

Siqilgan loyihalar
Сжатые проекты
Compressed projects

%@ böşagan
освободилось %1
%1 freed

%@ böşaydi
Освободится %1
Frees %1

Yana %@ böşatiş mumkin
Можно освободить ещё %1
%1 more can be freed

%@ qölda tanlanadi
%1 выбирается вручную
%1 to select by hand

Yana %@ ta
Ещё %1
%1 more

Böşatiş mumkin
Можно освободить
Can be freed

Bölimga ötiş
Перейти в раздел
Go to the section

%@ böşaşi mumkin
Можно освободить %1
%1 can be freed

%@ ta eski loyiha aniqlandi
Найдено старых проектов: %1
%1 old {1:project|projects} found

%@ ta loyiha muzda
Во льду %1 {1:проект|проекта|проектов}
%1 {1:project|projects} on ice

%@ topildi
Найдено %1
%1 found

%@, jami %@
%1, всего %2
%1, %2 in all

Bir xil fayllar qidirilmoqda
Поиск дубликатов
Looking for duplicates

Bir xil fayllarni qidiriş
Найти дубликаты
Look for duplicates

Katta fayllarni qidiriş
Найти большие файлы
Look for large files

Işlatilmaydigan ilovalar yöq
Неиспользуемых приложений нет
No unused apps

Katta fayllar aniqlanmadi
Большие файлы не найдены
No large files found

Katta fayllar aniqlanmadi
Больших файлов не обнаружено
No large files found

Loyihalar muzda saqlanadi, Savatdagi asli öçiriladi
Проекты сохранятся во льду, оригиналы в Корзине удалятся
The projects stay in ice, the originals in the Trash are deleted

Bu bölimni tekşiriş uçun diskka ruxsat kerak
Для проверки этого раздела нужен доступ к диску
Scanning this section needs disk access

Savatga
В Корзину
To the Trash

Tarix
История
History

Boşqa
Другое
Other

Ekran va Zoom yozuvlari
Записи экрана и Zoom
Screen and Zoom recordings

Örnatuvçi fayllar
Установщики
Installers

Tugagan işlar
Законченные работы
Finished work

Eski versiyalar
Старые версии
Old versions

Yiğiş natijalari
Результаты сборки
Build results

Paketlar
Пакеты
Packages

Uzoq vaqt oçilmagan
Давно не открывали
Not opened for long

Bir xil nusxalar
Одинаковые копии
Identical copies

Yarim yil oçilmagan
Полгода не открывали
Unopened for half a year

Bir oy oçilmagan
Месяц не открывали
Unopened for a month

Yarim yil tegilmagan
Полгода не трогали
Untouched for half a year

Ikki oy tegilmagan
Два месяца не трогали
Untouched for two months

Qayta tiklab bölmaydi
Восстановить нельзя
Cannot be restored

Yangi versiyasi mavjud
Есть новая версия
A newer version is here

Eskirgan yoki qayta yaratiladigan fayllar
Устаревшие или создаваемые заново
Outdated or created again when needed

Tizimi bu Macʼda örnatilmagan
Их система не установлена на этом Mac
Their system is not installed on this Mac

3 oydan beri oçilmagan
Не открывали 3 месяца
Not opened for 3 months

Har biridan bitta nusxa saqlanadi
Сохраняется по одной копии
One copy of each is kept

Ilovasi örnatilgan
Программа установлена
The app is installed

Öçirilgan ilovalardan qolgan
Осталось от удалённых программ
Left by removed apps

Ilova bu Macʼda örnatilmagan
Программа не установлена на этом Mac
The app is not installed on this Mac

Ilova öçirilgan, %@ ta qoldiq aniqlandi
Приложение удалено, найдено остатков: %1
The app was removed, %1 {1:leftover|leftovers} found

%@ ta joyda
В %1 {1:месте|местах|местах}
In %1 {1:place|places}

Ilova qayta örnatilgan
Программа снова установлена
The app has been installed again

Oxirgi oçilgan sana böyiça
По дате последнего открытия
By the date last opened

Muzlatilganda böşaydigan joy
Место, которое освободит заморозка
Space freed by freezing

%@ töxtatildi
%1: остановлено
%1 has stopped

%@ uzildi
%1 отключён
%1 is ejected

%@ yopildi
%1: закрыто
%1 is closed

%@ yopilmadi
%1 не закрывается
%1 did not close

Hali töxtamadi
Ещё не остановилось
Not stopped yet

Mac qayta yonganda avtomatik işga tuşadi
После перезагрузки Mac запустится автоматически
Starts automatically when the Mac restarts

Macʼni qayta işga tuşiriş kerak
Нужно перезагрузить Mac
The Mac needs a restart

Majburan töxtatilsinmi?
Остановить принудительно?
Force it to stop?

Majburan yopilsinmi?
Закрыть принудительно?
Force it to quit?

Qayta oçiş
Открыть снова
Open again

Saqlanmagan özgarişlar yöqoladi
Несохранённые изменения будут потеряны
Unsaved changes will be lost

Oçiq oynalarini tekşiriş kerak
Проверьте открытые окна
Check its open windows

Qurilmani uziş mumkin
Устройство можно отключить
It can be unplugged

Tizim sozlamalarida Kiriş obyektlari bölimidan yoqiş kerak
Включите в Системных настройках, раздел «Объекты входа»
Turn it on in System Settings, Login Items

Tugallanmagan iş yöqoladi
Незавершённая работа будет потеряна
Unfinished work will be lost

Töxtamadi
Не остановилось
Did not stop

Undagi fayl oçiq: %@
Файл на нём открыт: %1
A file on it is open: %1

Undagi oçiq fayllarni yopiş kerak
Нужно закрыть открытые на нём файлы
The open files on it must be closed

Wi‑Fi qayta ulanmadi
Wi‑Fi не переподключился
Wi‑Fi did not reconnect

Menyu qatoridagi Wi‑Fi belgisidan tarmoqni tanlaş kerak
Выберите сеть в значке Wi‑Fi в строке меню
Choose a network from the Wi‑Fi icon in the menu bar

Cubeam oçilmadi
Cubeam не открылся
Cubeam did not open

Nusxalandi
Скопировано
Copied

%@ Macʼni qotirdi
Mac завис из‑за %1
%1 froze the Mac

Bu Wi‑Fi himoyasiz
Этот Wi‑Fi без защиты
This Wi‑Fi is not protected

Internet
Интернет
Internet

Lokal IP
Локальный IP
Local IP

Ölçanmoqda
Измерение
Measuring

Qayta ulaş
Переподключить
Reconnect

Fayllar Savatda topilmadi
Файлов в Корзине нет
The files are not in the Trash

Qurilmalar
Устройства
Devices

Router
Роутер
Router

Siqilgan
Сжато
Compressed

Taşqi IP
Внешний IP
Public IP

Tekşirilmagan
Не проверено
Not checked

Serverlarni töxtatiş
Остановить серверы
Stop the servers

Yuklab oliş
Загрузка
Download

Zaxira
Запас
Cached

Tezlik ölçanmadi
Скорость не измерена
Speed was not measured

Belgi yonidagi son
Число рядом со значком
Number beside the icon

Kartalar
Карточки
Cards

Zaryad
Заряд
Charge

Cubeam sozlamalarida qayta yoqiladi
Включается снова в настройках Cubeam
Can be turned on again in Cubeam settings

%@ ta unutilgan server xotirani egallamoqda
Память занимают забытые серверы: %1
%1 forgotten {1:server takes|servers take} up memory

%@, avtomatik yakunlanadi
%1, завершится автоматически
%1, ends automatically

5 daqiqa
5 минут
5 minutes

%@ böş qoldi
Свободно %1
%1 left

Boşqa jarayonlar navbatda
Другие процессы в очереди
Other processes are waiting

Eng köpi: %@, %@
Больше всех: %1, %2
Most of it: %1, %2

Eng köpi: %@, haftada %@
Больше всех: %1, %2 за неделю
Most of it: %1, %2 a week

Faqat belgi
Только значок
Icon only

Heç narsa, faqat belgi
Ничего, только значок
Nothing, only the icon

Jim
Тихо
Silent

Klaviatura
Клавиатура
Keyboard

Mac va ekran %@ gaça öçmaydi
Mac и экран не выключатся до %1
The Mac and its screen stay on until %1

Mac tezligi pasaytirilgan
Скорость Mac снижена
The Mac’s speed is reduced

Mac va ekran öçmaydi
Mac и экран не выключаются
The Mac and its screen stay on

Quloqçin
Наушники
Headphones

Siçqonça
Мышь
Mouse

Telefon
Телефон
Phone

Trekpad
Трекпад
Trackpad

ğilofi %@%
футляр %1%
case %1%

Jönatiş
Отдача
Upload

Tozalaş musiqasi
Музыка очистки
Clean-up music

Musiqani eşitiş
Послушать
Listen

Musiqa balandligi
Громкость музыки
Music volume

Tozalaş musiqasini öçiriş
Выключить музыку очистки
Turn the clean-up music off

Tozalaş musiqasini yoqiş
Включить музыку очистки
Turn the clean-up music on

%@ işlatilgandan keyin %@ böş qoladi.
После использования %1 останется свободно %2.
After %1 is used, %2 stays free.

%@ javobi, %@
Ответ %1, %2
Answered by %1, %2

Mac %@ kundan beri öçirilmagan. Qayta işga tuşirilganda band xotira böşaydi.
Mac не выключался %1 {1:день|дня|дней}. Перезагрузка освободит занятую память.
The Mac has been on for %1 {1:day|days}. A restart frees the memory in use.

%@ ta fayl bir neça marta saqlangan: %@
%1 {1:файл сохранён|файла сохранено|файлов сохранено} по нескольку раз: %2
%1 {1:file is|files are} saved more than once: %2

%@ ta ilova uzoq vaqt oçilmagan: %@
%1 {1:программу|программы|программ} давно не открывали: %2
%1 {1:app has|apps have} not been opened for long: %2

%@ ta katta fayl: %@
%1 {1:большой файл|больших файла|больших файлов}: %2
%1 large {1:file|files}: %2

%@ ta tugagan loyiha nusxasi: %@
%1 {1:копия законченной работы|копии законченной работы|копий законченной работы}: %2
%1 {1:copy|copies} of finished work: %2

%@ʼni yopiş
Закрыть %1
Quit %1

AI ulaş
Подключить ИИ
Connect an AI

AIʼdan söraş
Спросить ИИ
Ask the AI

Marhamat
Пожалуйста
You are welcome

Internet tezligini ölçaş kerak
Нужно измерить скорость интернета
The internet speed needs measuring

Batareyani nima yeyapti?
Что расходует батарею?
What is using the battery?

Bexatar tozalanadigani
Что можно убрать спокойно
Safe to clean

Bir neça marta saqlangan fayllar
Файлы, сохранённые по нескольку раз
Files saved more than once

Bir xil fayllar qidirilmagan
Поиск дубликатов не проводился
Duplicates have not been searched for

Bu Macʼda batareya yöq
В этом Mac нет батареи
This Mac has no battery

Bu ilovalar yopilsa, zaryad uzoqroq yetadi.
Если закрыть эти программы, заряда хватит дольше.
The charge lasts longer if these apps are closed.

Bunday savollar uçun AI kaliti kerak.
Для таких вопросов нужен ключ ИИ.
Questions like this need an AI key.

Javob uçun avval diskni tekşiriş kerak
Для ответа сначала нужно проверить диск
The disk must be scanned first

Savol tuşunilmadi
Вопрос не понят
The question was not understood

Fayl, papka yoki ilova nomini aniq yozing.
Напишите точное название файла, папки или программы.
Write the exact name of the file, folder or app.

Bu zaxira nusxa: %@
Это резервная копия: %1
This is a backup: %1

Yagona nusxa bölişi mumkin, şuning uçun öçiriş taklif qilinmaydi.
Она может быть единственной, поэтому удаление не предлагается.
It may be the only copy, so deleting it is not suggested.

Bu savolga javob yöq
Ответа на этот вопрос нет
There is no answer to this question

Öçirişdan oldin körib çiqiş kerak: %@
Перед удалением нужно просмотреть: %1
Look through it before deleting: %1

Cubeam javobi, bepul
Ответ Cubeam, бесплатно
Answered by Cubeam, free

Diskda egallangan joy
Занятое место на диске
Space used on the disk

Disk hajmi %@.
Объём диска %1.
The disk holds %1.

Eng katta fayllar qaysi?
Какие файлы самые большие?
Which files are the largest?

Eng katta ilovalar
Самые большие программы
The largest apps

Protsessorni eng köp band qilayotganlar
Больше всего нагружают процессор
Using the processor most

Eng köp joyni nima egallagan?
Что занимает больше всего места?
What takes the most space?

Eng köp xotira egallaganlar
Больше всего занимают память
Using the most memory

Fayllarni köriş
Посмотреть файлы
See the files

Öçiriş mumkin. %@ böşaydi
Можно удалить. Освободится %1
It can be deleted. %1 will be freed

Har biridan bitta nusxa saqlanadi.
Сохраняется по одной копии.
One copy of each is kept.

Harorat meʼyorda: çip %@
Температура в норме: чип %1
The temperature is normal: chip at %1

meʼyorda
в норме
normal

yuqori
высокая
high

qizib ketgan
перегрев
overheated

Sekinlaşiş sababi aniqlanmadi
Причина замедления не обнаружена
No cause of slowness found

Eng köp quvvat sarflayotganlar
Больше всего расходуют энергию
Using the most power

Hozir öçirib bölmaydi
Сейчас удалить нельзя
It cannot be deleted now

Böş joy %@ böladi, %@ uçun yetarli emas
Будет свободно %1, для %2 недостаточно
%1 will be free, not enough for %2

Ilova maʼlumotlari ham öçiriladi.
Данные программы тоже удаляются.
The app’s data is deleted too.

Qayta yaratiladi yoki serverda saqlangan.
Создаются заново или сохранены на сервере.
Created again or saved on a server.

Ilovalarni köriş
Посмотреть программы
See the apps

Işlatilmasa, öçiriş mumkin: %@
Если не используется, можно удалить: %1
If it is not used, it can be deleted: %1

Joy qayerga ketdi?
Куда делось место?
Where did the space go?

Egallangan joy, sekinlaşiş sababi va keraksiz fayllar aniqlanadi.
Определяются занятое место, причина замедления и лишние файлы.
Finds what takes up space, what slows the Mac down and which files are junk.

Hozir %@ böş
Сейчас свободно %1
%1 free now

%@ böladi
Будет %1
Will be %1

yana %@ kerak
нужно ещё %1
%1 more needed

Siz uçun
Для вас
For you

macOS uçun
Для macOS
For macOS

Eng köp joyni «%@» egallamoqda
Больше всего места забирает «%1»
“%1” is taking the most space

Oxirgi 7 kunda %@
За последние 7 дней %1
%1 in the last 7 days

%@ böş joy qiliş mumkin
Можно получить %1 свободного места
%1 can be free

%@ siz uçun, %@ macOS uçun. Böş joy qolmasa, Mac sekinlaşadi va yangilanmaydi.
%1 для вас, %2 для macOS. Без свободного места Mac замедляется и не обновляется.
%1 for you, %2 for macOS. With no free space the Mac slows down and cannot update.

%@ uçun yetarli, macOS uçun kam qoladi
Для %1 достаточно, для macOS останется мало
Enough for %1, little is left for macOS

Keyin %@ böş qoladi, macOS uçun %@ kerak.
Затем останется %1, для macOS нужно %2.
%1 will be left then, macOS needs %2.

Qolgan joyni “Disk orbitasi” sahifasidan tanlab böşatiş mumkin.
Остальное можно выбрать на странице «Орбита диска».
The rest can be chosen on the “Disk orbit” page.

Boşqa variantlar
Другие варианты
Other options

Googleʼdan yuklab olingan nusxa. Asli Google hisobida bölişi mumkin.
Копия, скачанная из Google. Оригинал может быть в аккаунте Google.
A copy downloaded from Google. The original may be in the Google account.

Katta hajmli, uzoq vaqt oçilmagan.
Большой, давно не открывали.
Large, not opened for a long time.

Qöşimça fayllar
Дополнительные файлы
More files

Öçiriladiganlarini tanlang.
Отметьте то, что нужно удалить.
Select what to delete.

Keyingi savollarni tasdiqsiz yuboriş
Отправлять следующие вопросы без подтверждения
Send later questions without confirmation

Keraksiz fayllar izlanmoqda
Поиск лишних файлов
Looking for junk files

Joy oçib ber
Освободи место
Free up space

Joy yetarli: %@ böş
Места достаточно: свободно %1
There is enough room: %1 free

Öçiriş uçun tasdiq kerak.
Нужно ли это, знаете только вы.
Only you know whether you need it.

Savatdan öçirilgan fayllarni qayta tiklab bölmaydi.
Удалённое из Корзины восстановить нельзя.
Files deleted from the Trash cannot be restored.

macOS va himoyalangan papkalar hajmi %@.
macOS и защищённые папки занимают %1.
macOS and protected folders take %1.

Şundan %@ «%@» içida. 
Из них %1 — в «%2». 
%1 of it is in “%2”. 

Yakunlanişini kutiş yoki uni töxtatiş kerak.
Нужно дождаться завершения или остановить эту работу.
It has to finish or be stopped.

Eng köp yuklama berayotgan ilovani yopiş kerak.
Нужно закрыть программу с самой большой нагрузкой.
The app with the heaviest load should be closed.

Loyihalarni köriş
Посмотреть проекты
See the projects

Mac haqida savolingizni yozing
Спросите о своём Mac
Ask about your Mac

Harorat Mac tezligiga taʼsir qilmayapti
Нагрев не влияет на скорость Mac
Heat is not affecting the Mac’s speed

Mac nega qiziyapti?
Почему Mac греется?
Why is my Mac hot?

Xotira yetarli emas. Maʼlumotning bir qismi diskka köçirilmoqda.
Памяти недостаточно. Часть данных переносится на диск.
There is not enough memory. Part of the data is being moved to the disk.

Maʼlumotlari bilan birga öçiriladi. Ilovani qayta örnatiş mumkin.
Удаляются вместе с данными. Программу можно установить снова.
Deleted together with its data. The app can be installed again.

Menyu qatoridagi Cubeam panelida «Internet» bölimini tanlang. Tezlik past bölsa, sabab tarmoqda.
В панели Cubeam в строке меню выберите «Интернет». Если скорость низкая, причина в сети.
In the Cubeam panel in the menu bar, choose “Internet”. If the speed is low, the cause is the network.

Murakkab savollar uçun
Для сложных вопросов
For harder questions

Savolingizni yozing
Напишите вопрос
Write a question

Nimani tozalasa böladi?
Что можно очистить?
What can I clean up?

Nomini tekşiring yoki “Disk orbitasi” sahifasidan izlang.
Проверьте название или найдите на странице «Орбита диска».
Check the name or look for it on the “Disk orbit” page.

Nusxalarni köriş
Посмотреть копии
See the duplicates

Oxirgi %@ kunda qöşilgani
Прибавилось за %1 {1:день|дня|дней}
Added in the last %1 {1:day|days}

Oxirgi 7 kunda %@ kamaydi.
За последние 7 дней стало меньше на %1.
%1 less than 7 days ago.

Oxirgi 7 kunda %@ qöşildi.
За последние 7 дней прибавилось %1.
%1 more than 7 days ago.

Oxirgi marta %@ oçilgan.
Последний раз открывали %1.
Last opened %1.

Oxirgi oçilgan sana böyiça aniqlandi.
Определено по дате последнего открытия.
Found by the date last opened.

Oxirgi oçilgan sana aniqlanmadi.
Дата последнего открытия не определена.
The date last opened is unknown.

Qidiruv “Bir xil fayllar” bölimida boşlanadi.
Поиск запускается в разделе «Дубликаты».
The search starts in “Duplicates”.

Qolgan ilovalar
Остальные программы
The other apps

Qolgani, körib çiqiladi
Остальное, нужно посмотреть
The rest, to look through

Savatni böşatiş mumkin
Корзину можно очистить
You can empty the Trash

Savat böş
Корзина пуста
The Trash is empty

Savolda tilga olingan
Упомянуто в вопросе
Named in the question

Serverni töxtatiş
Остановить сервер
Stop the server

Mac soviguniça uning tezligi pasaytiriladi.
До остывания скорость Mac снижена.
Its speed is reduced until it cools.

Söraş
Спросить
Ask

Tarixni köriş
Открыть историю
See the history

Tozalaşga ötiş
Перейти к очистке
Go to clean-up

Tugagan loyiha nusxasi yöq
Копий законченных работ нет
No copies of finished work

Işlatilmoqda yoki macOS tomonidan himoyalangan.
Используется или защищено macOS.
It is in use or protected by macOS.

Savatdagi fayllar hajmi %@.
Объём файлов в Корзине %1.
The files in the Trash take %1.

Uzoq vaqt oçilmagan. Öçiriladiganlarini tanlang.
Давно не открывали. Отметьте то, что нужно удалить.
Not opened for long. Select what to delete.

Xaritada köriş
Открыть карту
See the map

Yana %@ fayl orasidan tanlaş mumkin.
Ещё %1 файлов можно просмотреть и выбрать.
Another %1 can be looked through and chosen.

Sababni aniqlaş uçun Mac sekinlaşgan paytda tekşiriş kerak.
Чтобы определить причину, проверку нужно провести во время замедления.
To find the cause, the Mac must be checked while it is slow.

Öçiriş mumkin emas
Удалять нельзя
It must not be deleted

«%@» %@ joy egallagan.
«%1» занимает %2.
“%1” takes up %2.

«%@» macOS uçun zarur. Öçirilsa, Mac yoki ilovalar işlamay qolişi mumkin.
«%1» нужно для macOS. После удаления Mac или программы могут перестать работать.
macOS needs “%1”. If it is deleted, the Mac or its apps may stop working.

Çip harorati %@.
Температура чипа %1.
The chip is at %1.

Tanlanadigan fayllar
Файлы на выбор
Files to choose from

%@ butunlay öçiriladi
Будет удалено навсегда: %1
%1 will be deleted for good

%@ butunlay öçiriladi, %@ Savatga köçiriladi
%1 удалится навсегда, %2 — в Корзину
Deletes %1 for good, moves %2 to the Trash

Kerakli fayllar keyin qayta yaratiladi
Нужные файлы создадутся заново
The files that are needed will be created again

Savatda %@ qoldi
В Корзине осталось %1
%1 left in the Trash

Savatda %@ tanlandi
В Корзине выбрано %1
%1 selected in the Trash

Papka bir neça ilovaga tegişli
Папка принадлежит нескольким программам
The folder belongs to several apps

Faqat quyidagi qismini öçiriş mumkin.
Удалить можно только следующую часть.
Only the part below can be deleted.

Uni öçiriş mumkin emas.
Удалять её нельзя.
It must not be deleted.

Kerak bölganda qayta yaratiladi.
Создаётся заново при необходимости.
Created again when needed.

«%@» nomli %@ ta papka aniqlandi
Найдено папок с названием «%1»: %2
%2 {2:folder|folders} named “%1” found

Keraklisini tanlang.
Выберите нужную.
Choose the right one.

Öçirilsa, Mac yoki ilovalar işlamay qolişi mumkin.
После удаления Mac или программы могут перестать работать.
If it is deleted, the Mac or its apps may stop working.

%@ yopilsa, yana %@ böşaydi.
Если закрыть %1, освободится ещё %2.
Closing %1 frees another %2.

Nomini yozing yoki papkani tanlang.
Напишите название или выберите папку.
Write the name or choose the folder.

%@ dasturiga tegişli, öçiriş mumkin
Принадлежит %1, можно удалить
It belongs to %1 and can be deleted

%@ dasturiga tegişli, bir qismini öçiriş mumkin
Принадлежит %1, часть можно удалить
It belongs to %1, part of it can be deleted

%@ dasturiga tegişli, dastur oçiq
Принадлежит %1, программа открыта
It belongs to %1, which is open

Avval ilovani yopiş kerak.
Сначала нужно закрыть программу.
The app must be closed first.

%@ dasturiga tegişli, öçiriş mumkin emas
Принадлежит %1, удалять нельзя
It belongs to %1 and must not be deleted

Ilova işlaşi uçun zarur.
Нужно для работы программы.
The app needs it to work.

%@ dasturidan qolgan, öçiriş mumkin
Осталось от %1, можно удалить
Left behind by %1, it can be deleted

Ilova bu Macʼda örnatilmagan.
Программа не установлена на этом Mac.
The app is not installed on this Mac.

%@ dasturidan qolgan, bir qismini öçiriş mumkin
Осталось от %1, часть можно удалить
Left behind by %1, part of it can be deleted

%@ dasturidan qolgan, öçiriş mumkin emas
Осталось от %1, удалять нельзя
Left behind by %1, it must not be deleted

Içida şaxsiy fayllar bölişi mumkin.
Внутри могут быть личные файлы.
There may be personal files in it.

Bir neça ilovaga tegişli, öçiriş mumkin emas
Принадлежит нескольким программам, удалять нельзя
It belongs to several apps and must not be deleted

macOS uçun zarur, öçiriş mumkin emas
Нужно для macOS, удалять нельзя
macOS needs it, it must not be deleted

«%@» dasturiga tegişli, öçiriş mumkin
Принадлежит «%1», можно удалить
It belongs to “%1” and can be deleted

«%@» dasturiga tegişli
Принадлежит «%1»
It belongs to “%1”

Terminal dasturi. Öçiriş mumkinligi tasdiqlanmadi.
Программа Терминала. Возможность удаления не подтверждена.
A Terminal tool. Whether it can be deleted is not confirmed.

Egasi aniqlanmadi, öçiriş mumkin
Владелец не определён, можно удалить
Its owner was not identified, it can be deleted

Egasi aniqlanmadi
Владелец не определён
Its owner was not identified

Papkani körsatiş
Показать папку
Show the folder

Ilova şu yerdan işlagan
Программа работала отсюда
The app ran from here

Papka ilovaning içki nomi bilan atalgan
Папка названа внутренним именем программы
The folder carries the app’s inner name

Bu uning xato hisoboti
Это её отчёт об ошибке
It is a crash report of the app

macOS bu papkani unga açgan
macOS создала эту папку для неё
macOS made this folder for it

Ilova bu papkani öziniki deb körsatgan
Программа указывает эту папку как свою
The app itself claims this folder

Bu fayl uni işga tuşiradi
Этот файл её запускает
This file starts it

Faqat unga xizmat qiladi
Служит только ей
It serves only this app

U bilan birga örnatilgan
Установлено вместе с ней
It was installed together with it

Içida uning imzosi bor
Внутри есть её подпись
Its signature is inside

Içida uni çiqargan kompaniyaning imzosi bor
Внутри есть подпись её разработчика
Its maker’s signature is inside

Içida uning nomi yozilgan
Внутри записано её имя
Its name is written inside

Içida uning manzili yozilgan
Внутри записан путь к ней
The path to it is written inside

Içidagi hamma narsa uniki
Всё внутри принадлежит ей
Everything inside belongs to it

Fayllarida macOS qöygan belgi şu ilovaniki
На файлах стоит отметка macOS об этой программе
macOS marked its files as made by this app

Nomi ilovaning nomi bilan bir xil
Название совпадает с именем программы
It has the same name as the app

Nomi ilovaning nomiga öxşaydi
Название похоже на имя программы
Its name is close to the app’s

Uni çiqargan kompaniyaning nomi bilan atalgan
Названо именем разработчика
It is named after the app’s maker

Ilovaning özida şu papka yozilgan
Эта папка записана в самой программе
The app itself mentions this folder

Oçiq röyxatda bu papka şu ilovaniki deb yozilgan
В открытом списке эта папка указана как папка этой программы
A public list names this folder as the app’s

Ilova uni hozir işlatmoqda
Программа использует её прямо сейчас
The app is using it right now

Ilova işlagan paytlarda özgargan
Менялось, когда программа работала
It changed while the app was running

Ilovaning papkasi içida joylaşgan
Лежит внутри папки программы
It lies inside the app’s folder

Ilova bilan birga paydo bölgan
Появилось вместе с программой
It appeared together with the app

Şuni
Эту
This one

«%@» nimaniki, öçirsam böladimi?
Чьё это «%1», можно удалить?
Whose is “%1”, can I delete it?

«%@» nimaniki?
Чьё это «%1»?
Whose is “%1”?

Joy oçiş
Освободить место
Make room

%@ joy oçiş
Освободить %1
Free up %1

%@ joy böşatildi
Освобождено %1
%1 freed

Böş joy %@ ga yetdi, %@ uçun yetarli
Свободно %1, для %2 достаточно
%1 is free, enough for %2

Böş joy %@ ga yetdi, yana %@ kerak
Свободно %1, нужно ещё %2
%1 is free, %2 more is needed

Tugagan worktreeʼlarni öçiriş
Удалять законченные worktree
Remove finished worktrees

Claude Code, Codex va Cursor oçganlari, işi GitHubʼga yetib borgan bölsa
Те, что открыли Claude Code, Codex и Cursor, когда их работа уже на GitHub
Those opened by Claude Code, Codex and Cursor, once their work is on GitHub

Joy kam qolganda xabar beriş
Сообщать, когда мало места
Notify when space runs low

Böş joy çegaradan kamaysa, öçiriş mumkin bölganlar körsatiladi
Если свободного места меньше порога, покажет, что можно удалить
Below the limit, it shows what can be removed

Çegara
Порог
Limit

Hozir %@ böş. Finder köproq körsatadi: u tozalanadigan joyni ham qöşadi.
Сейчас свободно %1. Finder показывает больше: он прибавляет очищаемое место.
%1 is free now. Finder shows more because it adds purgeable space.

PR yuborilganda söraş
Спрашивать, когда отправлен PR
Ask once the PR is sent

Hamma commit GitHubʼda bölişi bilan bitta savol çiqadi
Один вопрос, как только все коммиты на GitHub
One question as soon as every commit is on GitHub

Merge bölganini söramasdan öçiriş
Удалять слитые без вопроса
Remove merged ones without asking

Bir soat davomida tegilmagan bölsa, xabarsiz öçiriladi
Удаляются без уведомления, если час их никто не трогал
Removed without a notice after an hour in which nobody touched them

PR va mergeʼni gh dasturi orqali biladi
Узнаёт о PR и слиянии через программу gh
Learns about PRs and merges through the gh tool

GitHub javob bermadi: %@. Ular haqida faqat joy kam qolganda xabar beriladi
GitHub не ответил: %1. О них сообщается только при нехватке места
GitHub did not answer: %1. For these, only low space is reported

%@ va yana %@ ta
%1 и ещё %2
%1 and %2 more

gh topilmadi. Usiz faqat joy kam qolganda xabar beriladi
gh не найден. Без него сообщается только о нехватке места
gh was not found. Without it, only low space is reported

gh hisobga kirmagan. Usiz faqat joy kam qolganda xabar beriladi
gh не вошёл в аккаунт. Без него сообщается только о нехватке места
gh is not signed in. Without it, only low space is reported

Qanday ulanadi?
Как подключить?
How to connect?

Savollar şu yerdan çiqadi. Mac bilan birga oçiladi
Вопросы появляются отсюда. Открывается вместе с Mac
Questions appear from here. Opens together with the Mac

Yoqiş
Включить
Turn on

Söramay öçiriladigan loyihalar
Проекты, где удаляется без вопроса
Projects cleaned without asking

Öçirilganlar
Удалённые
Removed

Hali heç narsa öçmagan
Пока ничего не удалено
Nothing has been removed yet

%@ ta, 30 kun içida qaytarsa böladi
%1, можно вернуть в течение 30 дней
%1, can be brought back within 30 days

Körsatiş…
Показать…
Show…

Butunlay öçadi, Savatga tuşmaydi. .env kabi fayllar 30 kun şu Macʼda saqlanadi.
Удаляются насовсем, мимо Корзины. Файлы вроде .env хранятся 30 дней на этом Mac.
Removed for good, not to the Trash. Files like .env are kept on this Mac for 30 days.

Bu loyihada yana söralsin
Снова спрашивать в этом проекте
Ask again in this project

%@: yana söralsin
%1: снова спрашивать
%1: ask again

Qayta yaratiladigan keş %@.
Восстановимый кэш: %1.
Rebuildable caches: %1.

Tugagan %@ ta worktree va keş %@.
{1:Законченный|Законченные|Законченные} %1 worktree и кэш: %2.
%1 finished {1:worktree|worktrees} and caches: %2.

Tugagan %@ ta worktree %@.
{1:Законченный|Законченные|Законченные} %1 worktree: %2.
%1 finished {1:worktree|worktrees}: %2.

Joy tez kamayyapti
Место быстро уходит
Space is going fast

%@ qoldi, oxirgi soatda %@ ketdi.
Осталось %1, за последний час ушло %2.
%1 left, %2 went in the last hour.

Belgilangani öçsa, %@ böladi
Без отмеченного станет %1
Without the ticked ones it will be %1

Qayta yaratiladigan keş öçsa, %@ böladi
Без восстановимого кэша станет %1
Without rebuildable caches it will be %1

%@ ta worktree va qayta yaratiladigan keş öçsa, %@ böladi
Без %1 worktree и восстановимого кэша станет %2
Without %1 {1:worktree|worktrees} and rebuildable caches it will be %2

Tugagan %@ ta worktree öçirilsa, %@ böladi
Если удалить %1 {1:законченный|законченных|законченных} worktree, станет %2
With %1 finished {1:worktree|worktrees} removed it will be %2

%@ joy qoldi
Осталось %1
%1 left

%@ ta iş yakunlandi
{1:Закончена|Закончены|Закончено} %1 {1:работа|работы|работ}
%1 {1:job is|jobs are} done

PRʼlari yuborildi. Worktreeʼlarini öçiriş mumkin.
Их PR отправлены. Их worktree можно удалить.
Their PRs are sent. Their worktrees can be removed.

%@ böşaydi.
Освободится %1.
Frees %1.

%@ merge böldi
%1: слито
%1 is merged

%@ işi yakunlandi
%1: работа закончена
%1 is done

Worktreeʼni öçiriş mumkin.
Worktree можно удалить.
The worktree can be removed.

PR yuborildi. Worktreeʼni öçiriş mumkin.
PR отправлен. Worktree можно удалить.
The PR is sent. The worktree can be removed.

%@ içidagi %@ va yana %@ tasi, %@.
%2 и ещё %3 в %1, %4.
%2 and %3 more in %1, %4.

%@ içidagi %@, %@.
%2 в %1, %3.
%2 in %1, %3.

%@ ta narsa faqat şu yerda
%1 {1:вещь есть|вещи есть|вещей есть} только здесь
%1 {1:thing is|things are} only here

Bitta papka faqat şu yerda
Одна папка есть только здесь
One folder is only here

Bitta fayl faqat şu yerda
Один файл есть только здесь
One file is only here

Gitʼda ham, boşqa joyda ham yöq.
Ни в Git, ни где-то ещё его нет.
It is neither in Git nor anywhere else.

Keş öçdi, %@ böşadi.
Кэш удалён, освободилось %1.
The caches are gone, %1 is free again.

%@ ta worktree va keş öçdi, %@ böşadi.
Удалено %1 worktree и кэш, освободилось %2.
%1 {1:worktree|worktrees} and caches are gone, %2 is free again.

%@ ta worktree öçdi, %@ böşadi.
Удалено %1 worktree, освободилось %2.
%1 {1:worktree is|worktrees are} gone, %2 is free again.

Branch va PRʼlar joyida.
Ветки и PR на месте.
Branches and PRs are still there.

Joyi hali böşamadi: Time Machine nusxasi uni bir kungaça uşlab turadi
Место ещё не освободилось: копия Time Machine держит его до суток
The space is not free yet: a Time Machine snapshot holds it for up to a day

%@ tasi joyida qoldi.
%1 осталось на месте.
%1 stayed in place.

Endi %@ böş
Теперь свободно %1
%1 is free now

%@ öçdi
Удалено %1
%1 removed

%@ qaytdi
%1 снова на месте
%1 is back

%@ ta worktree qaytdi
Возвращено %1 worktree
%1 worktrees are back

Öz joyida turibdi, saqlangan fayllari ham
Стоит на прежнем месте, вместе с сохранёнными файлами
In its old place, with its kept files

Öz joyida turibdi
Стоит на прежнем месте
In its old place

merge bölgan
слит
merged

yuborilgan
отправлен
sent

Agent hozir işlayapti
Агент сейчас работает
An agent is working in it

Git uni qulflagan
Заблокирован в Git
Locked in Git

%@ ta fayl saqlanmagan
%1 {1:файл не сохранён|файла не сохранены|файлов не сохранены}
%1 {1:file is|files are} not saved

%@ ta commit faqat şu yerda
%1 {1:коммит|коммита|коммитов} только здесь
%1 {1:commit is|commits are} only here

Merge yarim yölda
Слияние не завершено
A merge is half done

Içida boşqa loyiha bor
Внутри есть другой проект
Another project is inside

Öqib bölmadi
Не удалось прочитать
Could not be read

PR hali yuborilmagan
PR ещё не отправлен
No PR yet

Hozirgina işlatilgan
Только что использовался
Used just now

%@ ta fayl faqat şu yerda
%1 {1:файл|файла|файлов} только здесь
%1 {1:file is|files are} only here

Işi hali tugamagan
Работа ещё не закончена
Its work is not finished yet

Qaytarilmoqda…
Возвращаем…
Bringing back…

Tozalanmoqda…
Очищаем…
Cleaning…

Qaytmadi
Не вернулось
It did not come back

Öçmadi
Не удалилось
It was not removed

Tozalaş · %@
Очистить · %1
Clean · %1

Ikkalasiga umumiy fayllar
Общие файлы обоих
Files both share

Uçalasiga umumiy fayllar
Общие файлы всех трёх
Files all three share

%@ tasiga umumiy fayllar
Общие файлы всех %1
Files all %1 share

Hammasi birga öçsa böşaydi
Освободятся, если удалить все
Freed only when all of them go

Qayta yaratiladigan keş
Восстановимый кэш
Rebuildable caches

Tugamagan, tegilmaydi
Не закончены, их не трогаем
Not finished, left alone

Hozir emas
Не сейчас
Not now

Bu loyihada doim ha
В этом проекте всегда да
Always yes in this project

Öçiriş · %@
Удалить · %1
Remove · %1

Joyida qoldiriş
Оставить
Keep it

Baribir öçiriş
Всё равно удалить
Remove anyway

çegara %@
порог %1
limit %1

hozir %@
сейчас %1
now %1

keyin %@
потом %1
then %1

GitHubʼga ulaş
Подключить GitHub
Connect GitHub

Cubeam PR va mergeʼni GitHubʼning öz dasturi gh orqali biladi. Parol yoki kalit Cubeamʼga berilmaydi.
Cubeam узнаёт о PR и слиянии через gh, программу самого GitHub. Пароль и ключ Cubeam не получает.
Cubeam learns about PRs and merges through gh, GitHub’s own tool. It never gets your password or key.

Terminalda ghʼni örnating
Установите gh в Терминале
Install gh in Terminal

GitHub hisobingizga kiring
Войдите в свой аккаунт GitHub
Sign in to your GitHub account

Keyin şu oynaga qayting. Ulaniş avtomatik aniqlanadi.
Затем вернитесь в это окно. Подключение определится автоматически.
Then come back to this window. The connection is noticed automatically.

Homebrew bölmasa: cli.github.com
Если нет Homebrew: cli.github.com
Without Homebrew: cli.github.com

Nusxalaş
Копировать
Copy

%@ ta tugagan worktree yiğilib qolgan
{1:Накопился|Накопились|Накопилось} %1 {1:законченный|законченных|законченных} worktree
%1 finished {1:worktree has|worktrees have} piled up

Öçirilsa, %@ böşaydi. Keyingilari avtomatik kuzatiladi.
После удаления освободится %1. За новыми Cubeam следит автоматически.
Removing them frees %1. New ones are watched automatically.

Yana %@ tasining işi tugamagan, ularga tegilmaydi.
Ещё %1 не закончены, их не трогаем.
%1 more {1:is|are} not finished and will be left alone.

Butunlay öçadi, Savatga tuşmaydi.
Удаляются насовсем, мимо Корзины.
Removed for good, not to the Trash.

%@ ta .env kabi fayl 30 kun saqlanadi.
%1 {1:файл|файла|файлов} вроде .env {1:хранится|хранятся|хранятся} 30 дней.
%1 {1:file|files} like .env {1:is|are} kept for 30 days.

1 ta, merge bölgan
1, слит
1, merged

%@ ta, hammasi merge bölgan
%1, все слиты
%1, all merged

%@ ta, PR yuborilgan
%1, PR отправлен
%1, PR sent

%@ ta, %@ tasi merge bölgan
%1, из них слито %2
%1, %2 of them merged

Öçirilgan worktreeʼlar
Удалённые worktree
Removed worktrees

Qaytarsangiz, git uni öşa joyda yana oçadi va .env kabi fayllar joyiga qöyiladi. node_modules kabilar qayta yuklanadi.
Если вернуть, git снова откроет его на том же месте, а файлы вроде .env встанут обратно. node_modules и подобное скачается заново.
Bring one back and git opens it again in the same place, with files like .env. Things like node_modules are downloaded again.

Saqlangan fayllarni hozir öçiriş…
Удалить сохранённые файлы сейчас…
Delete the kept files now…

Saqlangan fayllar butunlay öçiriladi
Сохранённые файлы будут удалены безвозвратно
The kept files will be deleted for good

Worktreeʼni keyin ham qaytarsa böladi, faqat .env kabi fayllarisiz.
Worktree можно будет вернуть и потом, но уже без файлов вроде .env.
Worktrees can still be brought back, only without files like .env.

%@ kun qoldi
{1:остался|осталось|осталось} %1 {1:день|дня|дней}
%1 {1:day|days} left

Qaytdi
Возвращён
Back

bugun %@
сегодня %1
today %1

keça %@
вчера %1
yesterday %1

Faqat şu yerda bor: %@
Есть только здесь: %1
Found only here: %1

Yana özgarmoqda
Всё ещё меняется
Still changing

%@ ta worktree öçdi
Удалено %1 worktree
%1 {1:worktree|worktrees} removed

Git uni yana oça olmadi
Git не смог открыть его снова
Git could not open it again

Worktree qaytdi, lekin saqlangan fayllarining hammasi joyiga tuşmadi
Worktree вернулся, но не все сохранённые файлы встали на место
The worktree is back, but not all of its kept files could be put in place

Tekşiruv ötkazilmagan
Проверка не проводилась
Not scanned yet

%@ fayl aniqlandi
Найдено файлов: %1
%1 of files found

Öçiriladigan fayllarni tanlaş kerak
Выберите файлы для удаления
Choose the files to delete

Fayllarni qayta tiklab bölmaydi
Восстановить файлы нельзя
The files cannot be restored

%@ butunlay öçirildi
Удалено навсегда: %1
%1 deleted for good

Fayllar tanlanmagan
Файлы не выбраны
No files selected

Keraksiz fayllarni izlaş
Поиск лишних файлов
Find junk files

Şaxsiy fayllar aniqlandi
Обнаружены личные файлы
Personal files found

Papka qaysi dasturga tegişli ekani aniqlanmadi
Не удалось определить, какой программе принадлежит папка
The app this folder belongs to was not identified

%@ dasturiga tegişli bölişi mumkin, lekin bu tasdiqlanmadi.
Возможно, она принадлежит %1, но это не подтверждено.
It may belong to %1, but this is not confirmed.

Kuniga örtaça %@ joy egallanmoqda
В среднем занимается %1 в день
%1 a day is being taken up on average

%@ Nusxalarning hammasi keraksiz.
%1 Все копии лишние.
%1 None of the copies are needed.

%@ Nusxalarning %@ qismi keraksiz.
%1 Лишних копий на %2.
%1 %2 of the copies are not needed.

Diskda böş joy kamayganda xabar yuboriladi
Уведомление придёт, когда на диске станет мало места
You will be notified when the disk runs low on space

%@ ta fayl
%1 {1:файл|файла|файлов}
%1 {1:file|files}

%@ ta qoldiq
%1 {1:остаток|остатка|остатков}
%1 {1:leftover|leftovers}

Ilovalar topilmadi
Приложения не найдены
No apps found

Fayllar topilmadi
Файлы не найдены
No files found

Papka aniqlanmadi
Папка не определена
The folder was not identified

Mac tinç işlayapti
Mac работает спокойно
The Mac is running calmly

Bluetooth uçun ruxsat yöq
Нет доступа к Bluetooth
No access to Bluetooth

Tizim sozlamalarida Maxfiylik bölimidan yoqiş kerak
Включается в Системных настройках, раздел «Конфиденциальность»
Allowed in System Settings, under Privacy

%@ ulanmadi
%1: не удалось подключить
%1 did not connect

%@ uzilmadi
%1: не удалось отключить
%1 did not disconnect

Qurilma yoqilgan va yaqin bölişi kerak
Устройство должно быть включено и рядом
The device has to be on and nearby

Kunlar
Дни
Days

Oylar
Месяцы
Months

Uy
Дом
Home

Işxona
Работа
Work

Kafe
Кафе
Café

Boşqa joy
Другое
Elsewhere

Oylik çegara
Лимит на месяц
Monthly limit

Kamaytiriş
Уменьшить
Less

Köpaytiriş
Увеличить
More

Nomini özgartiriş
Изменить название
Rename

sarflandi
израсходовано
used

%@ sarflandi
%1 израсходовано
%1 used

Şu oy
Этот месяц
This month

Internet sifati
Качество связи
Connection quality

Yaxşi
Хорошее
Good

Signal kuçsiz
Слабый сигнал
Weak signal

Tezligi
Скорость
Speed

Uzilgan
Отключено
Disconnected

Modem rejimi
Режим модема
Personal Hotspot

Javob bermayapti
Не отвечает
Not responding

Mobil aloqa
Мобильная связь
Mobile network

Provayder
Провайдер
Provider

Işlayapti
Работает
Working

%@ yopilsinmi?
Закрыть %1?
Close %1?

Nusxa olindi
Скопировано
Copied

%@, nusxa oliş
%1, скопировать
Copy %1

%@-yil
%1 год
%1

Oldingi
Назад
Previous

Keyingi
Вперёд
Next

Tanlovni bekor qiliş
Сбросить выбор
Clear the choice

Eng köp işlatgani
Больше всего трафика
Used the most

Hozirgi holatga qaytiş
Вернуться к текущему
Back to now

5 daqiqa oldin
5 минут назад
5 minutes ago

Jami %@ %@
Всего %1 %2
%1 %2 in all

Faol
Активен
Active

Tinç
Спокоен
Calm

Diskka köçirilgan xotira
Память, перенесённая на диск
Memory moved to the disk

Bekor ilovalar
Без дела: программы
Idle apps

Bekor serverlar
Без дела: серверы
Idle servers

Serverlar töxtatilsinmi?
Остановить серверы?
Stop the servers?

Şu hafta qöşildi
Добавилось за неделю
Added this week

%@ʼni çiqariş
Извлечь %1
Eject %1

Yozilyapti
Запись
Writing

Jami yozilgan
Записано
Written

Salomatligi
Состояние
Health

%@, %@ böş
%1, %2
%1, %2 free

Bugun, %@ böş
Сегодня свободно %1
Today, %1 free

%@ʼni uziş
Отключить %1
Disconnect %1

%@ʼni ulaş
Подключить %1
Connect %1

Batareyani eng köp sarflayotgani
Больше всего тратят батарею
Using the most battery

Batareya salomatligi
Состояние батареи
Battery health

%@ sikl
%1 {1:цикл|цикла|циклов}
%1 {1:cycle|cycles}

Çap quloqçin
Левый наушник
Left earbud

Öng quloqçin
Правый наушник
Right earbud

Quti
Футляр
Case

Uyqu rejimini bloklamoqda
Не даёт Mac уснуть
Keeping the Mac awake

%@ ta server
%1 {1:сервер|сервера|серверов}
%1 {1:server|servers}

%@ töxtatilsinmi?
Остановить %1?
Stop %1?

Unga ulangan saytlar işlamay qoladi
Связанные сайты перестанут работать
Sites that use it will stop working

Kodga tegilmaydi
Код останется как есть
The code is not touched

%@ʼni töxtatiş
Остановить %1
Stop %1

Macʼni uxlatiş
Усыпить Mac
Put the Mac to sleep

%@, tafsilot
%1, подробнее
%1, details

Böşatilyapti
Освобождается
Freeing

%@ böşadi
Освобождено %1
%1 freed

%@ %@ böşatiş
Освободить %1 %2
Free %1 %2

böş
свободно
free

%@ tozalaş
Очистить %1
Clean up %1

Zaryadli qurilma yöq
Нет устройств с зарядом
No devices with a battery

%@ gaça
До %1
Until %1

Disk tozalanyapti
Диск очищается
Cleaning the disk

Xotira yetişmayapti: %@
Не хватает памяти: %1
Memory is short: %1

%@ %@ xotira oldi
%1 занимает ещё %2 памяти
%1 took %2 of memory

Zaryadlagiç kuçsiz: %@
Слабое зарядное: %1
Weak charger: %1

Zaryadlagiç kuçsiz
Слабое зарядное устройство
Weak charger

%@ zaryadi tugayapti
%1: заряд на исходе
%1 is running low

%@ Macʼni band qilyapti
%1 нагружает Mac
%1 is keeping the Mac busy

Hozirgina %@ oldi
Только что занято ещё %1
Took %1 just now

Bir soatda %@ %@ oşdi
За час прибавилось %1 %2
Grew by %1 %2 in an hour

%@ kundan beri oçiq
Открыто уже %1 {1:день|дня|дней}
Open for %1 {1:day|days}

%@ da %@ soniya qotgan
В %1 завис на %2 {2:секунду|секунды|секунд}
Frozen at %1 for %2 {2:second|seconds}

jami %@
всего %1
%1 in all

%@ %@ soniyadan beri band
%1 занят уже %2 {2:секунду|секунды|секунд}
%1 busy for %2 {2:second|seconds}

%@ %@dan beri band
%1 занят уже %2
%1 busy for %2

Eng yuqorisi %@
Максимум %1
Peak %1

Internet uzildi: %@
Нет интернета: %1
No internet: %1

Internet uzildi: kabel
Нет интернета: кабель
No internet: cable

Internet uzildi: Wi‑Fi
Нет интернета: Wi‑Fi
No internet: Wi‑Fi

Internet uzildi: router
Нет интернета: роутер
No internet: router

Internet uzildi: mobil aloqa
Нет интернета: сотовая связь
No internet: mobile network

Internet uzildi: provayder
Нет интернета: провайдер
No internet: provider

Internet uzildi
Нет интернета
No internet

Kabel uzilgan
Кабель отключён
The cable is out

Kabelni tekşiring
Проверьте кабель
Check the cable

%@ uzilgan
%1: отключено
%1 is disconnected

%@ʼni tekşiring
Проверьте %1
Check %1

Wi‑Fi uzilgan
Wi‑Fi отключён
Wi‑Fi is disconnected

%@ javob bermayapti
%1 не отвечает
%1 is not responding

Router javob bermayapti
Роутер не отвечает
The router is not responding

Routerni öçirib yoqing
Перезапустите роутер
Turn the router off and on

Mobil aloqa yöq
Нет сотовой связи
No mobile network

Provayderda uziliş
Сбой у провайдера
The provider is down

Hozirgina uzildi
Только что пропал
Went down just now

Internet javob bermayapti
Интернет не отвечает
The internet is not responding

1 daqiqa
1 минута
1 minute

Hozirgina ulandi
Только что подключено
Joined just now

%@dan beri
Уже %1
For %1

Server
Сервер
Server

%@, %@ oçiq
%1, открыт %2
%1, open for %2

Yanvar
Январь
January

Fevral
Февраль
February

Mart
Март
March

Aprel
Апрель
April

May
Май
May

Iyun
Июнь
June

Iyul
Июль
July

Avgust
Август
August

Sentabr
Сентябрь
September

Oktabr
Октябрь
October

Noyabr
Ноябрь
November

Dekabr
Декабрь
December

Du
Пн
Mo

Se
Вт
Tu

Ço
Ср
We

Pa
Чт
Th

Ju
Пт
Fr

Şa
Сб
Sa

Ya
Вс
Su

Yakşanba
Воскресенье
Sunday

Duşanba
Понедельник
Monday

Seşanba
Вторник
Tuesday

Çorşanba
Среда
Wednesday

Payşanba
Четверг
Thursday

Juma
Пятница
Friday

Şanba
Суббота
Saturday

Ortiqça
Лишнее
Unneeded

Rasm va video
Фото и видео
Photos and videos

%@ oldin uzildi
Пропал %1 назад
Went down %1 ago

%@ kelyapti, %@ ketyapti
Поступает %1, уходит %2
%1 coming in, %2 going out

%@ga yetadi
Хватит на %1
%1 left

Himoya devori öçiq
Брандмауэр выключен
The firewall is off

Qoldiriş
Оставить
Keep

Savatga köçirilyapti
В Корзину
Moving to Trash

Öçirilyapti
Удаляется
Erasing

Ular hozir işlatilyapti yoki özgargan
Сейчас используются или изменились
They are in use or have changed

Fayllar öçirilmadi
Файлы не удалены
No files were erased

Fayllar qaytarilmadi
Файлы не возвращены
No files were put back

%@% qoldi
Осталось %1%
%1% left

Yopilmoqda
Закрывается
Closing

%@ hali töxtamadi
%1 ещё работает
%1 is still running

Mac qizib ketgan: %@
Mac перегрелся: %1
Mac is too hot: %1

%@ tasi qoldi
Осталось: %1
%1 left

%@ ta faylga macOS ruxsat bermadi
macOS не разрешила: %1 {1:файл|файла|файлов}
macOS did not allow %1 {1:file|files}

Uziş mumkin
Можно отключать
Safe to unplug

Band: %@
Занят: %1
In use: %1

Band
Занят
In use

Internet ulanişini tekşiriş kerak
Проверьте подключение к интернету
Check the internet connection

Uyqu rejimini öçiriş
Не давать Mac засыпать
Keep the Mac awake

4 soat
4 часа
4 hours

Doim
Всегда
Always

ayl/daq
об/мин
rpm

%@ töxtamadi
Не удалось остановить: %1
%1 did not stop

Majburan yopiş
Закрыть принудительно
Force quit

Majburan töxtatiş
Остановить принудительно
Force stop

%@ oçilmay qoladi
%1 перестанет открываться
%1 will stop opening

Keyin yana işga tuşişi mumkin
Может запуститься снова
It may start again

%@ tadan %@ tasi tanlangan
Выбрано %2 из %1
%2 of %1 selected

Qölda tanlanadi
Выбираются вручную
Selected by hand

%@ keraksiz
%1 лишнего
%1 of junk

Butunlay öçirilgan fayllarni qayta tiklab bölmaydi
Удалённые навсегда файлы восстановить нельзя
Files deleted for good cannot be restored

Öçirilgan fayllar kerak bölganda qayta yaratiladi
Удалённые файлы создаются заново при необходимости
Deleted files are created again when needed

Butunlay öçiriladi
Будет удалено навсегда
Will be deleted for good

Savatga köçiriladi
Переместится в Корзину
Will move to the Trash

Butunlay öçirildi
Удалено навсегда
Deleted for good

Kerak bölganda qayta yaratiladi yoki yuklanadi
При необходимости создаётся или скачивается заново
Created or downloaded again when needed

Cubeamʼda tanlanadi
Выбирается в Cubeam
Selected in Cubeam

Savatga köçirildi
В Корзине
Moved to the Trash

Tekşirilmadi
Проверка не выполнена
Not checked

Keyinroq qayta urinib köring
Повторите попытку позже
Please try again later

Röyxat yangilandi
Список обновлён
The list has been updated

Orqa fonda
В фоне
In the background

%@ ta xato
%1 {1:ошибка|ошибки|ошибок}
%1 {1:error|errors}

Skripti topilmadi
Скрипт не найден
Script not found

Xato bilan tugayapti
Завершается с ошибкой
Ends with an error

Oçiq qolgan
Осталось открытым
Left open

Özi işga tuşadi
Запускается сам
Starts by itself

oçiq
раскрыто
open

Papkasi
Папка
Folder

Qöşilgan
Добавлен
Added

Işlaşi
Работает
Runs

Oxirgi işi
Запуск
Last run

Xato, kod %@
Ошибка, код %1
Error, code %1

Yozuvi
Журнал
Log

Oçgan
Открыл
Opened by

%@ olib taşlansinmi?
Убрать %1?
Remove %1?

%@: %@ tasi olib taşlansinmi?
%1: убрать все %2?
%1: remove all %2?

Skriptning özi joyida qoladi
Сам скрипт останется на месте
The script itself stays in place

Skriptlar joyida qoladi
Скрипты останутся на месте
The scripts stay in place

%@ʼni olib taşlaş
Убрать %1
Remove %1

%@ tasini olib taşlaş
Убрать %1
Remove %1

Olib taşlandi
Убрано
Removed

Olib taşlanmoqda
Убирается
Removing

%@ olib taşlanmadi
Не удалось убрать: %1
%1 was not removed

%@ tasi olib taşlanmadi
Не удалось убрать: %1
%1 {1:was|were} not removed

Qaytarilmoqda
Возвращается
Putting back

%@ qaytarilmadi
Не удалось вернуть: %1
%1 was not put back

%@ qaytarildi
Возвращено: %1
%1 is back

har %@ soniyada
каждые %1 {1:секунду|секунды|секунд}
every %1 {1:second|seconds}

har daqiqada
каждую минуту
every minute

har %@ daqiqada
каждые %1 {1:минуту|минуты|минут}
every %1 {1:minute|minutes}

har soatda
каждый час
every hour

har %@ soatda
каждые %1 {1:час|часа|часов}
every %1 {1:hour|hours}

har kuni
каждый день
every day

har %@ kunda
каждые %1 {1:день|дня|дней}
every %1 {1:day|days}

har hafta
каждую неделю
every week

har oy
каждый месяц
every month

jadval böyiça
по расписанию
on a schedule

kerak bölganda
по необходимости
when needed

işlayapti
работает
running

hozir töxtagan
сейчас остановлен
stopped now

Mac yonganda
при входе
at login

Mac yonganda işga tuşadi
запускается при входе
starts at login

%@ diskida, disk uzilgan
%1, диск отключён
%1, not connected

%@ ta, %@ tasi işlayapti
{2:работает|работают|работают} %2 из %1
%2 of %1 running

%@ ta, Mac yonganda işga tuşadi
%1, запускаются при входе
%1, start at login

%@ soatdan beri
%1 {1:час|часа|часов}
%1 {1:hour|hours}

%@ kundan beri
%1 {1:день|дня|дней}
%1 {1:day|days}

Işlar jurnali
Журнал действий
Activity journal

Bajarilgan işlar va xatolar. 90 kun şu Macʼda saqlanadi.
Выполненные действия и ошибки. Хранится 90 дней на этом Mac.
What was done and what went wrong. Kept on this Mac for 90 days.

Xatolar
Ошибки
Errors

Hali yozuv yöq
Записей пока нет
Nothing here yet

Mos yozuv yöq
Подходящих записей нет
No matching entries

Fikr bilan yuboriş…
Отправить с отзывом…
Send with feedback…

yopiq
свёрнуто
closed

Xatolik
Ошибка
Error

Sabab
Причина
Reason

Qölda belgilangan
Отмечено вручную
Ticked by hand

Joyi
Где было
Place

va yana %@ ta
и ещё %1
and %1 more

Bajardi
Кем сделано
Done by

Avtomatik
Автоматически
Automatic

Xato kodi
Код ошибки
Error code

Asli öçirildi, muzlatgiçda saqlanmoqda
Оригинал удалён, проект хранится в морозилке
The original was deleted, the project is in the freezer

Joyiga qaytarildi
Возвращено на место
Put back

Muzlatgiçga olindi
Перенесено в морозилку
Moved to the freezer

Muzlatgiçdan qaytarildi
Возвращено из морозилки
Brought back from the freezer

Majburan yopildi
Закрыто принудительно
Forced to quit

Yangi versiya örnatildi
Установлена новая версия
New version installed

Kutilmaganda işdan töxtadi
Неожиданно завершил работу
Quit unexpectedly

Savatga köçirilmadi
Не перемещено в Корзину
Not moved to the Trash

Butunlay öçirilmadi
Не удалено навсегда
Not deleted for good

Joyiga qaytarilmadi
Не возвращено на место
Not put back

Muzlatgiçga olinmadi
Не перенесено в морозилку
Not moved to the freezer

Muzlatgiçdan qaytarilmadi
Не возвращено из морозилки
Not brought back from the freezer

Töxtatilmadi
Не остановлено
Not stopped

Yopilmadi
Не закрыто
Not closed

Majburan yopilmadi
Не закрыто даже принудительно
Could not be forced to quit

Yangilaniş
Обновление
Update

Tarmoq hisobi
Учёт трафика
Network usage

Kub tasviri
Изображение куба
Picture of the cube

Fayllarni tekşiriş
Проверка файлов
File scan

Yuboriladigan jurnal
Отправляемый журнал
The journal to be sent

Fayl, papka va loyiha nomlari ‹1› kabi raqam bilan almaştirilgan.
Имена файлов, папок и проектов заменены номерами вида ‹1›.
Names of files, folders and projects are replaced with numbers like ‹1›.

Işlar jurnali qöşilsin
Приложить журнал действий
Add the activity journal

Oxirgi 30 kun, %@ ta yozuv
Последние 30 дней, %1 {1:запись|записи|записей}
Last 30 days, %1 {1:entry|entries}

Matn yetib bordi, rasm va jurnal yuborilmadi.
Текст доставлен, изображения и журнал не отправлены.
The text arrived, the pictures and the journal did not.

Matn yetib bordi, jurnal yuborilmadi.
Текст доставлен, журнал не отправлен.
The text arrived, the journal did not.

Qayta yuboriş
Отправить ещё раз
Send again

Işlar
Действия
Actions

Texnik
Технические
Technical

Tafsilot
Подробности
Details

Tozalaş…
Очистить…
Clear…

Jurnal butunlay öçiriladi
Журнал будет удалён безвозвратно
The journal will be erased for good

Faqat yozuvlar öçadi, ularni qaytarib bölmaydi.
Удаляются только записи, вернуть их нельзя.
Only the entries are erased, they cannot be brought back.

Oyna %@ soniya javob bermadi
Окно не отвечало %1 {1:секунду|секунды|секунд}
The window did not respond for %1 {1:second|seconds}

Protsessor yoki disk uzoq band bölgan
Процессор или диск был долго занят
The processor or the disk was busy for long

Tekşiriş töxtatildi
Проверка остановлена
The check was stopped

Tekşirildi
Проверено
Checked

Tozalaş yakunlandi
Очистка завершена
The clean-up is over

Ilova öçirilgandan keyin qoldi
Осталось после удаления программы
Left after the app was removed

Işga tuşdi
Запущен
Started

Işini tugatdi
Завершил работу
Ended

Oldingi safar yopilmasdan töxtagan
В прошлый раз прервался без завершения
Stopped last time without being closed

Javob kelmadi
Ответ не получен
No answer came

Yuklab oliş %@, yuboriş %@
Загрузка %1, отправка %2
Download %1, upload %2

Yuklab oliş %@
Загрузка %1
Download %1

Tanlangan
Выбрано
Selected

Tanlanmagan
Не выбрано
Not selected

Qisman tanlangan
Выбрано частично
Partly selected

%@ Savatda
%1 в Корзине
%1 was deleted

Undan %@ fayl qoldi
Осталось %1 файлов
It left %1 of files

Ulardan %@ fayl qoldi
От них осталось %1 файлов
They left %1 of files

Savatga köçiriş · %@
В Корзину · %1
Move to Trash · %1

Boşqa taklif qilinmasin
Больше не предлагать
Don’t offer again

Vaqtinça fayl va sozlamalar
Временное и настройки
Temporary files and settings

Içki maʼlumoti
Внутренние данные
Inner data

Kiriş, yozişmalar, tarix
Вход, чаты, история
Sign-ins, messages, history

Loyiha va hujjatlar
Проекты и документы
Projects and documents

Joyida qoladi
Останется на месте
Stays in place

%@ köçirildi
%1 перемещено
%1 moved

Savat böşatilganda joy oçiladi
Место освободится после очистки Корзины
Space is freed when the Trash is emptied

%@ joyiga qaytdi
%1 возвращено на место
%1 put back

Fayllarning bir qismi Savatda qoldi
Часть файлов осталась в Корзине
Some of the files stayed in the Trash

%@ ta ilova qaytarildi
Возвращено приложений: %1
%1 apps are back

Fayllari ham joyiga qaytdi
Файлы тоже возвращены на место
The files are back in place too

Savatga köçirilmoqda…
Перемещаем в Корзину…
Moving to Trash…

Ilova Savatda yöq
Приложения нет в Корзине
The app is not in the Trash

Öçirilgan ilova qoldiğini taklif qiliş
Предлагать убрать остатки приложений
Offer to clear app leftovers

Ilova Savatga taşlanganda undan qolgan fayllarni ham Savatga köçiriş taklif qilinadi
Когда приложение отправлено в Корзину, предлагается убрать туда и оставшиеся от него файлы
When an app goes to the Trash, moving the files it left there is offered too
"""#
}
