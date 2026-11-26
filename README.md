# Spark — как собрать без Mac

1. Открой project.yml и codemagic.yaml, замени `com.example.spark` на свой Bundle ID (в обоих файлах одинаковый).
2. developer.apple.com → Identifiers: зарегистрируй этот Bundle ID (если ещё нет).
3. appstoreconnect.apple.com → Apps → "+" → New App: создай приложение Spark с этим Bundle ID.
4. App Store Connect → Users and Access → Integrations → App Store Connect API → создай ключ (роль App Manager), скачай .p8, запомни Issuer ID и Key ID.
5. Залей эту папку в новый репозиторий на GitHub.
6. codemagic.io → войти через GitHub → Add application → выбери репозиторий → "Codemagic YAML".
7. Team settings → Integrations → App Store Connect: добавь ключ (Issuer ID, Key ID, .p8) под именем `Spark`.
8. Start new build → workflow spark-ios. После сборки приложение появится в TestFlight.
9. На айфоне установи TestFlight, открой Spark и нажми "Установить".

Секретный режим: 7 быстрых нажатий на заголовок "Spark". Те же 7 нажатий скрывают его обратно. Он также прячется при сворачивании приложения.

## Вариант для Feather (без TestFlight)
Запусти в Codemagic workflow `spark-unsigned` (ключ App Store Connect не нужен). Скачай Spark-unsigned.ipa из Artifacts, открой в Feather, подпиши своим сертификатом (.p12 + .mobileprovision) и установи.

## Версия 2
Новое: редактирование, повторяющиеся события, категории и поиск, шаблоны тренировок, подсказка прошлого веса, графики прогресса, таймер отдыха, серия недель, Face ID для скрытого раздела, даты и «О ней», приоритеты идей, резервная копия (⚙️ в шапке).

## Версия 3
Сегодня (задачи, обратный отсчёт), деньги (расходы, бюджет), режим зала, план недели, рекорды и объём, поиск, кнопка «+», ссылки и бюджет подарков, настройки оформления и уведомлений.
