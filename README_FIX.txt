ИСПРАВЛЕНИЕ СБОРКИ NeVZapret v1.5

Предыдущий workflow не запускал Apply-v1.5.ps1, поэтому GitHub Actions продолжал собирать v1.4.
В этом архиве исправлены workflow и скрипт патча (добавление кнопки теперь не зависит от форматирования XAML).

Установка:
1. Распакуйте архив в корень репозитория ZaptetNet.
2. Замените одноимённые файлы.
3. Проверьте, что Profiles/AutoProfileDiscovery.cs уже есть в репозитории.
4. Сделайте commit/push в main или запустите Actions вручную.

В сборке появятся шаги Apply NeVZapret v1.5 patch и Verify v1.5 was applied.
Готовый артефакт: NeVZapret-win-x64-v1.5.
