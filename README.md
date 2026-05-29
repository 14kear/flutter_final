# Складской учет

Flutter-приложение для учета товаров на складе: вход, регистрация, список товаров, добавление товара с фото, генерация QR-кода и обработка взятия/возврата товара.

## Как запустить на Windows

```powershell
flutter pub get
flutter run -d windows
```

Если нужно собрать отдельное приложение:

```powershell
flutter build windows
```

## Тестовые аккаунты

- `admin@lab.local / admin123` - администратор
- `worker@lab.local / worker123` - сотрудник
- `viewer@lab.local / viewer123` - наблюдатель

## Что было добавлено

- Подключена единая тема приложения в `lib/main.dart`.
- Обновлена палитра, карточки, поля ввода, кнопки, SnackBar и переходы между страницами в `lib/theme/app_theme.dart`.
- Добавлен общий виджет мягкого появления элементов в `lib/widgets/app_motion.dart`.
- Обновлены экраны входа и регистрации: `lib/screens/login_screen.dart`, `lib/screens/register_screen.dart`.
- Обновлен список товаров: `lib/screens/product_list_screen.dart`.
- Обновлен экран добавления товара, фото-превью и блок QR-кода: `lib/screens/add_product_screen.dart`.
- Обновлена карточка товара и история действий: `lib/screens/product_detail_screen.dart`.
- Обновлен экран QR: `lib/screens/qr_scanner_screen.dart`.

## Важно для показа на Windows

Плагин `mobile_scanner` не регистрируется как Windows-плагин, поэтому на Windows добавлен демонстрационный режим QR-экрана: можно выбрать товар из списка или вставить данные QR-кода вручную. Логика взятия и возврата товара при этом остается той же, что и при сканировании.
