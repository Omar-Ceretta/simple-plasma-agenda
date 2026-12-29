// SPDX-License-Identifier: GPL-3.0-or-later
// Independent, read-only Akonadi client for Simple Plasma Agenda.
#include <Akonadi/Collection>
#include <Akonadi/CollectionColorAttribute>
#include <Akonadi/CollectionFetchJob>
#include <Akonadi/CollectionFetchScope>
#include <Akonadi/Item>
#include <Akonadi/ItemFetchJob>
#include <Akonadi/ItemFetchScope>
#include <KCalendarCore/Event>
#include <KCalendarCore/Incidence>
#include <KCalendarCore/MemoryCalendar>
#include <KCalendarCore/OccurrenceIterator>
#include <KCalendarCore/Recurrence>
#include <KConfig>
#include <KConfigGroup>
#include <QColor>
#include <QCommandLineParser>
#include <QCoreApplication>
#include <QDateTime>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSet>
#include <QSharedPointer>
#include <QStringList>
#include <QTextStream>
#include <QTimeZone>
#include <algorithm>
#include <cstdio>

using namespace KCalendarCore;

static int reportError(const char *code)
{
    // Do not log incidence summaries, descriptions, addresses or credentials.
    QTextStream(stderr) << "Simple Agenda: " << code << Qt::endl;
    return 1;
}

// Exact existing selection; missing, invalid and empty are distinct from "all".
static bool parseSelection(const QStringList &entries, QList<qint64> &ids)
{
    ids.clear();
    for (const auto &entry : entries) {
        const auto token = entry.trimmed();
        if (token.isEmpty()) continue;
        bool ok = false;
        const auto id = token.toLongLong(&ok);
        if (!ok || id <= 0) return false;
        if (!ids.contains(id)) ids.append(id);
    }
    return true;
}

static QString typeName(const Incidence::Ptr &inc)
{
    switch (inc->type()) {
    case IncidenceBase::TypeEvent: return QStringLiteral("Event");
    case IncidenceBase::TypeTodo: return QStringLiteral("Todo");
    case IncidenceBase::TypeJournal: return QStringLiteral("Journal");
    default: return {};
    }
}

// CalendarCore's occurrence iterator handles recurrence rules and exceptions.
// Widen the search for incidences already in progress at the start of today.
static QJsonArray rowsForCalendar(const MemoryCalendar &calendar, const QString &collectionId,
                                 const QString &color, const QDate &first, int days,
                                 const QTimeZone &zone, qint64 longestDays)
{
    const auto windowStart = first.startOfDay(zone);
    const auto windowEnd = first.addDays(days).startOfDay(zone);
    const auto queryStart = first.addDays(-longestDays).startOfDay(zone);
    OccurrenceIterator it(calendar, queryStart, windowEnd.addMSecs(-1));
    QJsonArray rows;
    QSet<QString> seen;
    while (it.hasNext()) {
        it.next();
        const auto inc = it.incidence();
        if (!inc || inc->status() == Incidence::StatusCanceled) continue;
        const auto kind = typeName(inc);
        if (kind.isEmpty()) continue;
        auto start = it.occurrenceStartDate();
        auto end = it.occurrenceEndDate();
        if (!start.isValid()) continue;
        if (inc->allDay()) {
            // All-day dates are civil dates, not UTC instants to be shifted.
            const auto startDate = start.date();
            const auto lastDate = end.isValid() && end.date() >= startDate
                ? end.date() : startDate;
            start = startDate.startOfDay(zone);
            // KCalendarCore's all-day end date is inclusive.
            end = lastDate.addDays(1).startOfDay(zone);
        } else {
            start = start.toTimeZone(zone);
            end = end.isValid() ? end.toTimeZone(zone) : start;
            if (end < start) end = start;
        }
        if (start >= windowEnd || (start < windowStart && end <= windowStart)) continue;
        const QDate day = std::max(first, start.date());
        if (day >= first.addDays(days)) continue;
        const auto startMs = start.toMSecsSinceEpoch();
        // Keep distinct entries with identical titles and times, but suppress
        // repeated emission of the same occurrence.
        const auto key = inc->uid() + QLatin1Char('|') + QString::number(startMs);
        if (seen.contains(key)) continue;
        seen.insert(key);
        rows.append(QJsonObject{
            {QStringLiteral("day"), day.toString(Qt::ISODate)},
            {QStringLiteral("uid"), inc->uid()},
            {QStringLiteral("collectionId"), collectionId},
            {QStringLiteral("title"), inc->summary()},
            {QStringLiteral("eventType"), kind},
            {QStringLiteral("eventColor"), color},
            {QStringLiteral("isAllDay"), inc->allDay()},
            {QStringLiteral("startMs"), double(startMs)},
            {QStringLiteral("endMs"), double(end.toMSecsSinceEpoch())}
        });
    }
    return rows;
}

// Tests with synthetic events only; no Akonadi session or personal data needed.
static int selfTest()
{
    QList<qint64> ids;
    if (!parseSelection({QStringLiteral("25"), QStringLiteral("25"), QStringLiteral("29")}, ids)
        || ids != QList<qint64>{25, 29}
        || parseSelection({QStringLiteral("25"), QStringLiteral("all")}, ids))
        return reportError("self-test selection");
    const QTimeZone zone("Europe/Rome");
    const QDate first(2026, 12, 29);
    MemoryCalendar calendar(zone);
    auto timed = Event::Ptr::create();
    timed->setUid(QStringLiteral("synthetic-timed"));
    timed->setSummary(QStringLiteral("Synthetic event"));
    timed->setDtStart(QDateTime(first, QTime(10, 0), zone));
    timed->setDtEnd(QDateTime(first, QTime(11, 0), zone));
    timed->recurrence()->setDaily(1);
    timed->recurrence()->setDuration(3);
    if (!calendar.addEvent(timed)) return reportError("self-test timed insertion");

    auto allDay = Event::Ptr::create();
    allDay->setUid(QStringLiteral("synthetic-all-day"));
    allDay->setAllDay(true);
    allDay->setDtStart(first.addDays(1).startOfDay(zone));
    allDay->setDtEnd(first.addDays(1).startOfDay(zone));
    if (!calendar.addEvent(allDay)) return reportError("self-test all-day insertion");

    const auto rows = rowsForCalendar(calendar, QStringLiteral("25"), QStringLiteral("#123456"), first, 3, zone, 1);
    int timedCount = 0, allDayCount = 0;
    for (const auto &value : rows) {
        const auto row = value.toObject();
        if (row.value(QStringLiteral("collectionId")).toString() != QStringLiteral("25")
            || row.value(QStringLiteral("eventColor")).toString() != QStringLiteral("#123456"))
            return reportError("self-test metadata");
        if (row.value(QStringLiteral("isAllDay")).toBool()) {
            ++allDayCount;
            if (row.value(QStringLiteral("day")).toString() != QStringLiteral("2026-12-30"))
                return reportError("self-test all-day date");
        } else {
            ++timedCount;
        }
    }
    if (timedCount != 3 || allDayCount != 1)
        return reportError("self-test recurrence or all-day count");
    QTextStream(stdout) << "SELF-TEST OK: selezione, ricorrenze, giorno intero, metadati." << Qt::endl;
    return 0;
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("simple-agenda-reader"));
    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addOption({QStringLiteral("days"), QStringLiteral("Number of calendar days (1-28)."),
                      QStringLiteral("days"), QStringLiteral("7")});
    parser.addOption({QStringLiteral("check"), QStringLiteral("Test live Akonadi; print counts only.")});
    parser.addOption({QStringLiteral("self-test"), QStringLiteral("Run synthetic, offline tests.")});
    parser.addOption({QStringLiteral("request"), QStringLiteral("Opaque request ID."),
                      QStringLiteral("id")});
    parser.process(app);
    if (parser.isSet(QStringLiteral("self-test"))) return selfTest();
    bool ok = false;
    const int days = parser.value(QStringLiteral("days")).toInt(&ok);
    if (!ok || days < 1 || days > 28) return reportError("invalid-lookahead");

    const KConfig config(QStringLiteral("plasmashellrc"), KConfig::SimpleConfig);
    const KConfigGroup group(&config, QStringLiteral("PIMEventsPlugin"));
    if (!group.hasKey("calendars")) return reportError("calendar-selection-missing");
    QList<qint64> ids;
    if (!parseSelection(group.readEntry("calendars", QStringList{}), ids))
        return reportError("calendar-selection-invalid");
    if (ids.isEmpty()) return reportError("calendar-selection-empty");

    // Older KOrganizer installations may store the same collection color
    // in eventviewsrc instead of Akonadi. Read it without generating or saving colors.
    const KConfig colorConfig(QStringLiteral("eventviewsrc"), KConfig::SimpleConfig);
    const KConfigGroup colorGroup(&colorConfig, QStringLiteral("Resources Colors"));
    const auto zone = QTimeZone::systemTimeZone();
    const auto first = QDate::currentDate();
    QJsonArray rows;
    QJsonArray selected;
    for (const auto id : ids) {
        const QString collectionId = QString::number(id);
        // Fetch metadata ONLY for an explicitly selected collection.
        const Akonadi::Collection requested(id);
        auto *collectionJob = new Akonadi::CollectionFetchJob(requested, Akonadi::CollectionFetchJob::Base, &app);
        collectionJob->setAutoDelete(false);
        collectionJob->fetchScope().setListFilter(Akonadi::CollectionFetchScope::NoFilter);
        if (!collectionJob->exec()) return reportError("collection-fetch-failed");
        const auto collections = collectionJob->collections();
        collectionJob->deleteLater();
        if (collections.size() != 1 || collections.first().id() != id)
            return reportError("selected-collection-not-found");
        const auto collection = collections.first();
        QString color;
        if (const auto *attr = collection.attribute<Akonadi::CollectionColorAttribute>();
            attr && attr->color().isValid()) {
            color = attr->color().name(QColor::HexRgb);
        } else if (colorGroup.hasKey(collectionId)) {
            const QColor legacy = colorGroup.readEntry(collectionId, QColor());
            if (legacy.isValid()) color = legacy.name(QColor::HexRgb);
        }

        // ItemFetchJob does not synchronize the remote calendar. Use only the
        // Akonadi local cache, never trigger network downloads in a polling job.
        auto *itemJob = new Akonadi::ItemFetchJob(collection, &app);
        itemJob->setAutoDelete(false);
        itemJob->fetchScope().fetchFullPayload(true);
        itemJob->fetchScope().setCacheOnly(true);
        if (!itemJob->exec()) return reportError("item-fetch-failed");
        const auto items = itemJob->items();
        itemJob->deleteLater();
        MemoryCalendar calendar(zone);
        qint64 longestDays = 1;
        for (const auto &item : items) {
            if (!item.hasPayload<Incidence::Ptr>()) {
                // Incomplete cached calendar data must not masquerade as an empty agenda.
                if (item.mimeType().startsWith(QStringLiteral("application/x-vnd.akonadi.calendar.")))
                    return reportError("calendar-payload-not-ready");
                continue;
            }
            const auto inc = item.payload<Incidence::Ptr>();
            if (!inc) return reportError("invalid-calendar-payload");
            if (typeName(inc).isEmpty()) continue;
            if (const auto event = inc.dynamicCast<Event>(); event && event->dtStart().isValid() && event->dtEnd().isValid()) {
                longestDays = std::max<qint64>(longestDays, event->dtStart().date().daysTo(event->dtEnd().date()) + 2);
            }
            if (!calendar.addIncidence(inc)) return reportError("calendar-incidence-insertion-failed");
        }
        const auto collectionRows = rowsForCalendar(calendar, collectionId, color, first, days, zone, longestDays);
        for (const auto &row : collectionRows) rows.append(row);
        selected.append(collectionId);
    }
    if (parser.isSet(QStringLiteral("check"))) {
        QStringList selectedIds;
        for (const auto &id : selected) selectedIds.append(id.toString());
        QTextStream(stdout) << "AKONADI OK | Calendari: " << selectedIds.join(QLatin1Char(','))
                            << " | Appuntamenti nel periodo: " << rows.size() << Qt::endl;
    } else {
        const QJsonObject result{
            {QStringLiteral("schema"), 1},
            {QStringLiteral("first"), first.toString(Qt::ISODate)},
            {QStringLiteral("days"), days},
            {QStringLiteral("collections"), selected},
            {QStringLiteral("events"), rows}
        };
        QTextStream(stdout) << QString::fromUtf8(QJsonDocument(result).toJson(QJsonDocument::Compact)) << Qt::endl;
    }
    return 0;
}
