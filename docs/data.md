# ОМ2. Какие данные нужны для одного чека

[Схема SQLite](../materials/schema.sql) · [Начальные данные](../materials/demo.sql) · [Процесс в PlantUML](../materials/checkout.puml)

Денежные значения храним в копейках, время — в UTC в формате ISO 8601. Длительность запроса измеряем монотонным таймером кассы. Метка времени в журнале нужна для поиска инцидента.

```mermaid
erDiagram
    receipt ||--|{ receipt_line : "содержит"
    receipt ||--o| decision : "запускает подбор"
    campaign_version o|--o{ decision : "объясняет выбор"
    decision o|--o| receipt_line : "добавляет товар"
    receipt ||--o{ event : "даёт события"
    decision o|--o{ event : "связано с событием"
    receipt ||--o{ complaint : "упомянут в обращении"
    receipt {
        INTEGER receipt_id PK
        TEXT terminal
        TEXT customer_ref
        TEXT group_name
        INTEGER revision
        TEXT status
        INTEGER total
        TEXT paid_at
    }
    receipt_line {
        INTEGER receipt_id PK, FK
        INTEGER line_no PK
        TEXT sku
        INTEGER qty
        INTEGER unit_price
        TEXT decision_id FK, UK
    }
    decision {
        TEXT decision_id PK
        TEXT request_id UK
        INTEGER receipt_id FK, UK
        INTEGER base_revision
        TEXT channel
        TEXT campaign_id FK
        INTEGER version FK
        TEXT state
        TEXT reason
        TEXT started_at
        INTEGER elapsed_ms
    }
    campaign_version {
        TEXT campaign_id PK
        INTEGER version PK
        INTEGER active
        INTEGER priority
        TEXT trigger_sku
        TEXT offer_sku
        INTEGER price
        TEXT valid_from
        TEXT valid_until
    }
    event {
        TEXT event_id PK
        INTEGER receipt_id FK
        TEXT decision_id FK
        TEXT kind
        TEXT occurred_at
        TEXT payload
        TEXT sent_at
    }
    complaint {
        TEXT complaint_id PK
        INTEGER receipt_id FK
        TEXT category
        TEXT received_at
    }
```

## Откуда берутся значения

| Этап | Читаем | Создаём или меняем |
| --- | --- | --- |
| Карта распознана | Чек 1042, POS-1, C17, версия 1, кофе за 60 000 коп. | Касса создаёт D1042 с request_id R1042 и состоянием PENDING. |
| Проверка | Согласие и отказ из системы согласий. Для разрешённого клиента — группа, признак покупки печенья из CRM, остаток и разрешённые категории из каталога кассы, активные правила. | Сохраняем группу и результат. Полную историю и согласие клиента в кассовую БД не копируем. |
| Показ | Чек всё ещё открыт, версия 1, прошло 120 мс. | В решении фиксируем K7, версию 3, причину COFFEE_AND_COOKIE_HISTORY, время ответа и SHOWN. Касса регистрирует offer_shown при отображении. |
| Применение | Состояние SHOWN, актуальность правила и согласия, версия чека. | В одной транзакции добавляем COOKIE × 1 по 8 000 коп., меняем итог на 68 000, версию на 2, статус решения на APPLIED и пишем offer_accepted. |
| Оплата | Зафиксированная сумма чека в PAYING. | После подтверждения сохраняем PAID, paid_at и purchase_completed с суммой и группой. |
| Жалоба | Оператор находит чек и версию правила по номеру. | Для пилота регистрирует категорию и время жалобы. Для прототипа достаточно тестовых записей. |

При opt-out CRM не вызываем, группа может остаться пустой. Источник группы для анализа — постоянное разбиение клиентов в CRM. Если из-за сбоя группа неизвестна, аналитика восстанавливает её по обезличенному ключу до расчёта метрик и отдельно показывает число несопоставленных чеков.

## Связи и ограничения

- Один чек может не иметь решения, например без карты. Уникальность receipt_id в decision ограничивает число подборов одним. Клиент может иметь много чеков, профиль принадлежит CRM.
- Пара campaign_id и version указывает на конкретную версию кампании. При изменении цены маркетинг создаёт новую версию. При таймауте или отказе до выбора оба поля пусты.
- Обычные позиции не имеют decision_id. Для акционной позиции уникальный decision_id и составной внешний ключ исключают вторую строку по той же акции и привязку к чужому чеку.
- Из PENDING разрешён один переход в SHOWN, DISABLED, NO_OFFER, ERROR, TIMEOUT или CANCELLED. Из SHOWN — в APPLIED, DECLINED или CANCELLED. Остальные состояния конечные. Сервер обновляет запись только при совпадении ожидаемого состояния. Ответ после таймаута не может перезаписать решение.
- Отмена до показа получает причину PAYMENT_STARTED или CART_CHANGED. Отзыв согласия после показа закрывает карточку с причиной CONSENT_REVOKED. Исходная причина показа остаётся в payload события offer_shown вместе с кампанией и версией.
- В event.payload хранится JSON с данными события. Пустое sent_at означает, что подтверждения доставки ещё нет. События предложения связаны с решением, покупка возможна и без него.

[Как работает касса](system.md) · [Как проверить расчёт](acceptance.md)
