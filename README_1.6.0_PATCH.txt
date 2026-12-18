NeVZapret v1.6.0

Файлы в корень репозитория с заменой: tools/Apply-v1.6.0.ps1, .github/workflows/dotnet-desktop.yml

1. Автоподхват движка: если в репозитории лежит папка с паком Zapret (где есть bin\winws2.exe),
   сборка кладёт её в engine\ рядом с NeVZapret.exe. При первом запуске приложение само выбирает engine\.
2. TCP timestamps включаются перед запуском движка (нужно профилям с tcp_ts=-600000; без этого YouTube даёт ERR_SSL_PROTOCOL_ERROR).
3. Telegram: домены дописываются в lists\list-general-user.txt, диапазоны в lists\ipset-all.txt (с маркером, один раз).
   Это не гарантирует работу Telegram Desktop: его серверы могут быть закрыты по IP.
Не компилировалось локально.
