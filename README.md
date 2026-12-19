# Circle to Search для Omarchy (`sid.circle-search`)

Нативный плагин Omarchy/Hyprland (Quickshell `service` + `bar-widget`) в минималистичном стиле Omarchy:

- Заморозка активного монитора в RAM (`$XDG_RUNTIME_DIR/circle-search`, уникальные файлы на сессию и автоочистка после завершения фоновых задач).
- Выделение прямоугольной рамкой с угловыми скобками, перетаскиванием области и подстройкой углов.
- **Компактная однострочная панель действий**:
  - `Enter` — поиск по картинке (`Google Lens`, `Яндекс`);
  - `Shift+Enter` — отправка в Gemini Web App;
  - `Tab` / `/` — раскрыть поле промпта и пресеты;
  - `Ctrl+C` — копировать кроп;
  - `Ctrl+S` — сохранить кроп;
  - `Esc` — закрыть меню, поле промпта или оверлей.
- **Поиск по картинке без сторонних загрузок**: кроп копируется в буфер (`wl-copy --type image/png`), открывается выбранный поисковик и выполняется авто-вставка `Ctrl+V` через `wtype` (с фолбэком на ручной `Ctrl+V` и тумблером в настройках).
- **Веб-приложение Gemini (без API)**: находит или открывает окно `https://gemini.google.com/app?hl=ru` через `omarchy-launch-webapp` (режим «В открытом окне» / «В новом окне» доступен в меню кнопки `Gemini ▾`), вставляет выделенный фрагмент и сообщение `Объясни, что на картинке` (с автоотправкой или вручную).
- **QR**: автоопределение QR-кодов в выделенной области (`zbarimg`).

## Установка и включение

```bash
git clone https://github.com/4upaCabra/omarchy-circle-search.git
cd omarchy-circle-search
ln -sfn "$PWD" ~/.config/omarchy/plugins/sid.circle-search
omarchy plugin enable sid.circle-search
```

Добавление хоткея (`SUPER + SHIFT + S`) в `~/.config/hypr/bindings.lua`:

```bash
./scripts/bind.sh --apply
```
