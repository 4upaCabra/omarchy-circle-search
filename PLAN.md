# План реализации плагина «Circle to Search» для Omarchy (`sid.circle-search`)

## 1. Утверждённая концепция

Нативный плагин Omarchy/Hyprland (`kinds: ["service", "bar-widget"]`, `keepLoaded: true`) в строгом минимализме Omarchy:

- **Выделение**: только прямоугольная рамка с угловыми скобками, перетаскиванием области мышью и подстройкой за углы.
- **Поиск по картинке**: **без загрузки на сторонние файлообменники** — кроп копируется в буфер (`wl-copy --type image/png`), открывается выбранный сайт (Google Lens, Яндекс Картинки) и выполняется авто-вставка `Ctrl+V` через `wtype` (с фолбэком на буфер и настройкой паузы/выключения).
- **ИИ через веб-приложение Gemini (без API)**: плагин фокусирует или запускает окно `https://gemini.google.com/app?hl=ru` (`omarchy-launch-webapp`), автоматически вставляет картинку и сообщение через `wl-copy` + `wtype` (поддержка режимов «В открытом окне» и «В новом окне»).
- **QR**: автоопределение QR-кодов (`zbarimg`).
- **Панель действий**: компактная однострочная `ActionPill` с раскрываемым полем промпта (`✎`, `Tab` или `/`) и пресетами.
- **Локализация и стандарты Omarchy**: `WidgetButton` с Nerd Font глифом (`󰍉`), `root.bar.run()`, `omarchy-notification-send`, `textFormat: Text.PlainText`, `Commons.Translations` (`i18n/en.json`, `i18n/ru.json`), `Commons.I18n.formatNumber`, RTL-стрелка.
- **Установка**: `omarchy plugin add https://github.com/4upaCabra/omarchy-circle-search.git --enable` и `scripts/bind.sh --apply`.
