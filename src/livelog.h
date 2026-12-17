/*
 * SPDX-License-Identifier: Apache-2.0
 *
 * In-memory copy of the application's log, for the live log panel.
 *
 * Header-only and free of QObject on purpose: the Qt message handlers call it
 * from any thread, before and after the ImageWriter exists, and it must not
 * need moc or a CMake entry (the test targets compile imagewriter.cpp too).
 */
#pragma once

#include <QDateTime>
#include <QMutex>
#include <QMutexLocker>
#include <QString>
#include <QStringList>

#include <deque>
#include <functional>

class LiveLog
{
public:
    using Sink = std::function<void(const QString &)>;

    static void append(const QString &message)
    {
        // Leaked deliberately: a message can arrive during static destruction.
        State &s = state();
        const QString line =
            QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss.zzz")) + QLatin1Char(' ') + message;
        Sink sink;
        {
            QMutexLocker lock(&s.mutex);
            s.lines.push_back(line);
            while (s.lines.size() > kMaxLines)
                s.lines.pop_front();
            sink = s.sink;
        }
        // Outside the lock: the sink may itself log.
        if (sink)
            sink(line);
    }

    static QStringList recent()
    {
        State &s = state();
        QMutexLocker lock(&s.mutex);
        QStringList out;
        out.reserve(static_cast<qsizetype>(s.lines.size()));
        for (const QString &l : s.lines)
            out.append(l);
        return out;
    }

    // One listener at a time; `owner` lets a destroyed ImageWriter remove its
    // own sink without removing a newer one's.
    static void setSink(const void *owner, Sink sink)
    {
        State &s = state();
        QMutexLocker lock(&s.mutex);
        s.owner = owner;
        s.sink = std::move(sink);
    }

    static void clearSink(const void *owner)
    {
        State &s = state();
        QMutexLocker lock(&s.mutex);
        if (s.owner == owner) {
            s.owner = nullptr;
            s.sink = nullptr;
        }
    }

private:
    static constexpr size_t kMaxLines = 2000;

    struct State {
        QMutex mutex;
        std::deque<QString> lines;
        Sink sink;
        const void *owner = nullptr;
    };

    static State &state()
    {
        static State *s = new State;
        return *s;
    }
};
