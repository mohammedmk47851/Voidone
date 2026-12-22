#include "GameModel.h"

#include <QDebug>
#include <QDir>
#include <QFileInfo>
#include <QProcess>
#include <QSqlError>
#include <QSqlQuery>
#include <QVariantMap>
#include <QDateTime>
#include <QRegularExpression>
#include <algorithm>
#include <functional>
#include <utility>

namespace {

const QString kConnectionName = QStringLiteral("voidone-main");

bool isBlockedExecutable(const QFileInfo &file)
{
    const QString lower = file.completeBaseName().toLower();
    static const QStringList blocked = {
        QStringLiteral("uninstall"), QStringLiteral("setup"),
        QStringLiteral("install"), QStringLiteral("installer"),
        QStringLiteral("vcredist"), QStringLiteral("dxsetup"),
        QStringLiteral("dotnet"), QStringLiteral("crash"),
        QStringLiteral("crashhandler"), QStringLiteral("updater"),
        QStringLiteral("update"), QStringLiteral("patcher"),
        QStringLiteral("helper"), QStringLiteral("service"),
        QStringLiteral("agent"), QStringLiteral("bootstrapper")
    };

    for (const QString &token : blocked) {
        if (lower.contains(token))
            return true;
    }
    return false;
}

int compareByName(const GameRecord &a, const GameRecord &b)
{
    const int byName = QString::compare(a.name, b.name, Qt::CaseInsensitive);
    if (byName != 0)
        return byName;
    return QString::compare(a.exePath, b.exePath, Qt::CaseInsensitive);
}

QVariantMap recordToMap(const GameRecord &game)
{
    QVariantMap map;
    map.insert(QStringLiteral("id"), game.id);
    map.insert(QStringLiteral("name"), game.name);
    map.insert(QStringLiteral("exePath"), game.exePath);
    map.insert(QStringLiteral("iconPath"), game.iconPath);
    map.insert(QStringLiteral("platform"), game.platform);
    map.insert(QStringLiteral("source"), game.source);
    map.insert(QStringLiteral("workingDir"), game.workingDir);
    map.insert(QStringLiteral("launchArgs"), game.launchArgs);
    map.insert(QStringLiteral("playSeconds"), game.playSeconds);
    map.insert(QStringLiteral("playCount"), game.playCount);
    map.insert(QStringLiteral("lastPlayed"), game.lastPlayed);
    map.insert(QStringLiteral("favorite"), game.favorite);
    map.insert(QStringLiteral("hidden"), game.hidden);
    return map;
}

} // namespace

GameModel::GameModel(QObject *parent) : QAbstractListModel(parent) {}

int GameModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid())
        return 0;
    return m_games.size();
}

QVariant GameModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_games.size())
        return {};

    const GameRecord &game = m_games.at(index.row());

    switch (role) {
    case IdRole: return game.id;
    case NameRole: return game.name;
    case ExePathRole: return game.exePath;
    case IconPathRole: return game.iconPath;
    case PlatformRole: return game.platform;
    case SourceRole: return game.source;
    case WorkingDirRole: return game.workingDir;
    case LaunchArgsRole: return game.launchArgs;
    case PlaySecondsRole: return game.playSeconds;
    case PlayCountRole: return game.playCount;
    case LastPlayedRole: return game.lastPlayed;
    case FavoriteRole: return game.favorite;
    case HiddenRole: return game.hidden;
    default: return {};
    }
}

QHash<int, QByteArray> GameModel::roleNames() const
{
    return {
        {IdRole, "id"},
        {NameRole, "name"},
        {ExePathRole, "exePath"},
        {IconPathRole, "iconPath"},
        {PlatformRole, "platform"},
        {SourceRole, "source"}, {WorkingDirRole, "workingDir"}, {LaunchArgsRole, "launchArgs"},
        {PlaySecondsRole, "playSeconds"}, {PlayCountRole, "playCount"}, {LastPlayedRole, "lastPlayed"},
        {FavoriteRole, "favorite"}, {HiddenRole, "hidden"}
    };
}

int GameModel::totalCount() const
{
    int total = 0;
    for (const auto &game : std::as_const(m_allGames)) {
        if (!game.hidden)
            ++total;
    }
    return total;
}

int GameModel::favoriteCount() const
{
    int total = 0;
    for (const auto &game : std::as_const(m_allGames)) {
        if (!game.hidden && game.favorite)
            ++total;
    }
    return total;
}

int GameModel::hiddenCount() const
{
    int total = 0;
    for (const auto &game : std::as_const(m_allGames)) {
        if (game.hidden)
            ++total;
    }
    return total;
}

void GameModel::bumpRevision()
{
    ++m_revision;
    emit revisionChanged();
}

void GameModel::rebuildVisible()
{
    QVector<GameRecord> visible;
    visible.reserve(m_allGames.size());

    const QString needle = m_searchText.trimmed();
    const bool hiddenView = (m_filterMode == QLatin1String("hidden"));

    for (const auto &game : std::as_const(m_allGames)) {
        // The hidden filter is the only mode that shows hidden games.
        if (hiddenView != game.hidden)
            continue;
        if (m_filterMode == QLatin1String("favorites") && !game.favorite)
            continue;
        if (m_filterMode == QLatin1String("steam")
            && game.platform.compare(QLatin1String("Steam"), Qt::CaseInsensitive) != 0)
            continue;
        if (m_filterMode == QLatin1String("custom")
            && game.platform.compare(QLatin1String("Steam"), Qt::CaseInsensitive) == 0)
            continue;
        if (!needle.isEmpty()
            && !game.name.contains(needle, Qt::CaseInsensitive)
            && !game.platform.contains(needle, Qt::CaseInsensitive)
            && !game.exePath.contains(needle, Qt::CaseInsensitive)) {
            continue;
        }
        visible.append(game);
    }

    if (m_sortMode == QLatin1String("recent")) {
        std::sort(visible.begin(), visible.end(), [](const GameRecord &a, const GameRecord &b) {
            if (a.lastPlayed != b.lastPlayed)
                return a.lastPlayed > b.lastPlayed;
            return compareByName(a, b) < 0;
        });
    } else if (m_sortMode == QLatin1String("added")) {
        // Row ids are monotonic, so a descending id is insertion order.
        std::sort(visible.begin(), visible.end(), [](const GameRecord &a, const GameRecord &b) {
            if (a.id != b.id)
                return a.id > b.id;
            return compareByName(a, b) < 0;
        });
    } else {
        std::sort(visible.begin(), visible.end(), [](const GameRecord &a, const GameRecord &b) {
            return compareByName(a, b) < 0;
        });
    }

    beginResetModel();
    m_games = visible;
    endResetModel();
    bumpRevision();
    emit countChanged();
}

void GameModel::loadGamesFromDatabase()
{
    m_allGames = Database::getAllGames();
    rebuildVisible();
}

bool GameModel::addNewGame(const QString &name, const QString &exePath, const QString &iconPath)
{
    const QString trimmedName = name.trimmed();
    const QString trimmedExePath = exePath.trimmed();
    if (trimmedName.isEmpty() || trimmedExePath.isEmpty()) {
        qWarning() << "[VoidOne] Refusing to add game with an empty name or executable path.";
        return false;
    }

    const QFileInfo exeInfo(trimmedExePath);
    if (!exeInfo.isFile() || exeInfo.isSymLink()) {
        qWarning() << "[VoidOne] Refusing invalid game executable:" << trimmedExePath;
        return false;
    }

#if defined(Q_OS_WIN)
    if (!exeInfo.fileName().endsWith(".exe", Qt::CaseInsensitive)) {
        qWarning() << "[VoidOne] Refusing non-Windows executable:" << trimmedExePath;
        return false;
    }
#else
    if (!exeInfo.isExecutable()) {
        qWarning() << "[VoidOne] Refusing non-executable target:" << trimmedExePath;
        return false;
    }
#endif

    GameRecord game;
    game.name = trimmedName;
    game.exePath = exeInfo.absoluteFilePath();
    game.iconPath = iconPath.trimmed();
    game.platform = QStringLiteral("Custom");
    game.source = QStringLiteral("Local");
    game.workingDir = exeInfo.absolutePath();

    // Re-adding an existing executable must never discard user-authored launch
    // configuration. The database upsert also guards these columns, but keeping
    // the in-memory record consistent avoids a stale model row.
    for (const auto &existing : std::as_const(m_allGames)) {
        if (QFileInfo(existing.exePath).absoluteFilePath()
                .compare(game.exePath, Qt::CaseInsensitive) != 0) {
            continue;
        }
        game.launchArgs = existing.launchArgs;
        if (!existing.workingDir.trimmed().isEmpty())
            game.workingDir = existing.workingDir;
        if (game.iconPath.isEmpty())
            game.iconPath = existing.iconPath;
        break;
    }

    if (!Database::addGame(game))
        return false;

    loadGamesFromDatabase();
    return true;
}

QStringList GameModel::suggestExecutables(const QString &folderPath) const
{
    const QString cleanPath = folderPath.trimmed();
    if (cleanPath.isEmpty())
        return {};

    const QDir root(cleanPath);
    if (!root.exists())
        return {};

    struct Candidate {
        int score = 0;
        qint64 size = 0;
        QString path;
    };

    QList<Candidate> candidates;
    const QString folderName = root.dirName().toLower();

#if defined(Q_OS_WIN)
    const QStringList filters = {QStringLiteral("*.exe")};
    const QDir::Filters fileFilters = QDir::Files | QDir::NoDotAndDotDot | QDir::NoSymLinks;
#else
    const QStringList filters = {QStringLiteral("*")};
    const QDir::Filters fileFilters = QDir::Files | QDir::Executable |
                                      QDir::NoDotAndDotDot | QDir::NoSymLinks;
#endif

    std::function<void(const QDir &, int)> scan =
        [&](const QDir &dir, int depth) {
            const QFileInfoList files = dir.entryInfoList(filters, fileFilters, QDir::Name);
            for (const QFileInfo &file : files) {
                if (isBlockedExecutable(file))
                    continue;

#if !defined(Q_OS_WIN)
                if (!file.isExecutable())
                    continue;
#endif

                const QString stem = file.completeBaseName().toLower();
                int score = 0;

                if (depth == 0)
                    score += 30;
                else if (depth == 1)
                    score += 18;
                else
                    score += 8;

                if (stem == folderName)
                    score += 80;
                else if (!folderName.isEmpty() && stem.contains(folderName))
                    score += 30;

                // Prefer substantial binaries over tiny helper programs.
                if (file.size() > 50 * 1024 * 1024)
                    score += 20;
                else if (file.size() > 10 * 1024 * 1024)
                    score += 10;

                candidates.append({score, file.size(), file.absoluteFilePath()});
            }

            if (depth >= 2)
                return;

            const QFileInfoList dirs = dir.entryInfoList(
                QDir::Dirs | QDir::NoDotAndDotDot | QDir::NoSymLinks, QDir::Name);

            for (const QFileInfo &child : dirs)
                scan(QDir(child.absoluteFilePath()), depth + 1);
        };

    scan(root, 0);

    std::sort(candidates.begin(), candidates.end(), [](const Candidate &a, const Candidate &b) {
        if (a.score != b.score)
            return a.score > b.score;
        if (a.size != b.size)
            return a.size > b.size;
        return a.path < b.path;
    });

    QStringList result;
    for (const Candidate &candidate : std::as_const(candidates)) {
        if (!result.contains(candidate.path))
            result.append(candidate.path);
        if (result.size() >= 12)
            break;
    }

    return result;
}

bool GameModel::deleteGame(int id, int index)
{
    if (index < 0 || index >= m_games.size() || m_games.at(index).id != id)
        return false;

    if (!Database::removeGame(id))
        return false;

    loadGamesFromDatabase();
    return true;
}

bool GameModel::removeGame(int id)
{
    if (id < 0 || !Database::removeGame(id))
        return false;

    loadGamesFromDatabase();
    return true;
}

bool GameModel::launchGame(const QString &exePath)
{
    const QString trimmedPath = exePath.trimmed();
    if (trimmedPath.isEmpty()) {
        qWarning() << "[VoidOne] Refusing to launch an empty game path.";
        emit launchFailed(InvalidPath, trimmedPath);
        return false;
    }

    const QFileInfo targetInfo(trimmedPath);
    if (!targetInfo.isFile() || targetInfo.isSymLink()) {
        qWarning() << "[VoidOne] Refusing to launch non-file or symlink:" << trimmedPath;
        emit launchFailed(MissingFile, trimmedPath);
        return false;
    }

#if defined(Q_OS_WIN)
    if (!targetInfo.fileName().endsWith(".exe", Qt::CaseInsensitive)) {
        qWarning() << "[VoidOne] Refusing non-executable Windows target:" << trimmedPath;
        emit launchFailed(NotExecutable, trimmedPath);
        return false;
    }
#else
    if (!targetInfo.isExecutable()) {
        qWarning() << "[VoidOne] Refusing non-executable target:" << trimmedPath;
        emit launchFailed(NotExecutable, trimmedPath);
        return false;
    }
#endif

    const QString absolutePath = targetInfo.absoluteFilePath();
    QString workingDirectory = targetInfo.absolutePath();
    QStringList arguments;
    QSqlQuery options(QSqlDatabase::database(kConnectionName, false));
    options.prepare("SELECT launch_args, working_dir FROM games WHERE exe_path = :path");
    options.bindValue(":path", absolutePath);
    if (options.exec() && options.next()) {
        const QString savedArgs = options.value(0).toString();
        const QString savedDir = options.value(1).toString();
        if (!savedDir.trimmed().isEmpty() && QDir(savedDir).exists())
            workingDirectory = savedDir;
        if (!savedArgs.trimmed().isEmpty())
            arguments = QProcess::splitCommand(savedArgs);
    }

    int launchedId = -1;
    for (const auto &game : std::as_const(m_allGames)) {
        if (QFileInfo(game.exePath).absoluteFilePath() == absolutePath) {
            launchedId = game.id;
            break;
        }
    }

    qint64 pid = -1;
    if (!QProcess::startDetached(absolutePath, arguments, workingDirectory, &pid)) {
        qWarning() << "[VoidOne] Failed to launch game:" << absolutePath;
        emit launchFailed(StartFailed, absolutePath);
        return false;
    }

    const qint64 now = QDateTime::currentSecsSinceEpoch();
    QSqlQuery stats(QSqlDatabase::database(kConnectionName, false));
    stats.prepare("UPDATE games SET play_count = play_count + 1, last_played = :now WHERE exe_path = :path");
    stats.bindValue(":now", now);
    stats.bindValue(":path", absolutePath);
    stats.exec();

    // Update in place so the library keeps its scroll position and delegates.
    bool touched = false;
    for (auto &game : m_allGames) {
        if (game.id == launchedId) {
            game.playCount += 1;
            game.lastPlayed = now;
            touched = true;
        }
    }
    for (int row = 0; row < m_games.size(); ++row) {
        if (m_games.at(row).id != launchedId)
            continue;
        m_games[row].playCount += 1;
        m_games[row].lastPlayed = now;
        const QModelIndex idx = index(row, 0);
        emit dataChanged(idx, idx, {PlayCountRole, LastPlayedRole});
        break;
    }
    if (touched)
        bumpRevision();
    if (m_sortMode == QLatin1String("recent"))
        rebuildVisible();

    emit gameLaunched(launchedId);
    qInfo() << "[VoidOne] Game launched:" << absolutePath << "PID:" << pid;
    return true;
}

void GameModel::filter(const QString &searchText)
{
    setSearchText(searchText);
}

void GameModel::setSearchText(const QString &text)
{
    if (m_searchText == text)
        return;
    m_searchText = text;
    emit searchTextChanged();
    rebuildVisible();
}

void GameModel::setFilterMode(const QString &mode)
{
    const QString normalized = mode.trimmed().toLower();
    const QStringList allowed = {
        QStringLiteral("all"), QStringLiteral("favorites"),
        QStringLiteral("steam"), QStringLiteral("custom"), QStringLiteral("hidden")
    };
    const QString next = allowed.contains(normalized) ? normalized : QStringLiteral("all");
    if (m_filterMode == next)
        return;
    m_filterMode = next;
    emit filterModeChanged();
    rebuildVisible();
}

void GameModel::setSortMode(const QString &mode)
{
    const QString normalized = mode.trimmed().toLower();
    const QStringList allowed = {
        QStringLiteral("name"), QStringLiteral("recent"), QStringLiteral("added")
    };
    const QString next = allowed.contains(normalized) ? normalized : QStringLiteral("name");
    if (m_sortMode == next)
        return;
    m_sortMode = next;
    emit sortModeChanged();
    rebuildVisible();
}

void GameModel::setFavorite(int id, bool favorite)
{
    QSqlQuery q(QSqlDatabase::database(kConnectionName, false));
    q.prepare("UPDATE games SET favorite=:favorite WHERE id=:id");
    q.bindValue(":favorite", favorite ? 1 : 0);
    q.bindValue(":id", id);
    if (!q.exec()) {
        qWarning() << "[VoidOne] Could not update favorite state:" << q.lastError().text();
        return;
    }

    bool found = false;
    for (auto &game : m_allGames) {
        if (game.id == id) {
            game.favorite = favorite;
            found = true;
        }
    }
    if (!found)
        return;

    if (m_filterMode == QLatin1String("favorites")) {
        rebuildVisible();
        return;
    }

    for (int row = 0; row < m_games.size(); ++row) {
        if (m_games.at(row).id != id)
            continue;
        m_games[row].favorite = favorite;
        const QModelIndex idx = index(row, 0);
        emit dataChanged(idx, idx, {FavoriteRole});
        break;
    }
    bumpRevision();
    emit countChanged();
}

void GameModel::hideGame(int id, bool hidden)
{
    QSqlQuery q(QSqlDatabase::database(kConnectionName, false));
    q.prepare("UPDATE games SET hidden=:hidden WHERE id=:id");
    q.bindValue(":hidden", hidden ? 1 : 0);
    q.bindValue(":id", id);
    if (!q.exec()) {
        qWarning() << "[VoidOne] Could not update hidden state:" << q.lastError().text();
        return;
    }

    for (auto &game : m_allGames) {
        if (game.id == id)
            game.hidden = hidden;
    }

    const bool hiddenView = (m_filterMode == QLatin1String("hidden"));
    if (hiddenView == hidden) {
        // The game now belongs in the active view.
        rebuildVisible();
        return;
    }

    for (int row = 0; row < m_games.size(); ++row) {
        if (m_games.at(row).id != id)
            continue;
        beginRemoveRows(QModelIndex(), row, row);
        m_games.removeAt(row);
        endRemoveRows();
        break;
    }
    bumpRevision();
    emit countChanged();
}

void GameModel::updateLaunchOptions(int id, const QString &args, const QString &workingDir)
{
    QSqlQuery q(QSqlDatabase::database(kConnectionName, false));
    q.prepare("UPDATE games SET launch_args=:args, working_dir=:dir WHERE id=:id");
    q.bindValue(":args", args);
    q.bindValue(":dir", workingDir);
    q.bindValue(":id", id);
    if (!q.exec()) {
        qWarning() << "[VoidOne] Could not save launch options:" << q.lastError().text();
        return;
    }

    for (auto &game : m_allGames) {
        if (game.id != id)
            continue;
        game.launchArgs = args;
        game.workingDir = workingDir;
    }
    for (int row = 0; row < m_games.size(); ++row) {
        if (m_games.at(row).id != id)
            continue;
        m_games[row].launchArgs = args;
        m_games[row].workingDir = workingDir;
        const QModelIndex idx = index(row, 0);
        emit dataChanged(idx, idx, {LaunchArgsRole, WorkingDirRole});
        break;
    }
    bumpRevision();
}

QVariantMap GameModel::getGameDetails(int id) const
{
    for (const GameRecord &game : m_allGames) {
        if (game.id == id) {
            QVariantMap map = recordToMap(game);
            // Read-only hint for the details view. The file is never touched.
            map.insert(QStringLiteral("exists"), QFileInfo(game.exePath).isFile());
            return map;
        }
    }
    return {};
}

QVariantMap GameModel::findGameByPath(const QString &exePath) const
{
    const QString absolute = QFileInfo(exePath.trimmed()).absoluteFilePath();
    if (absolute.isEmpty())
        return {};
    for (const GameRecord &game : m_allGames) {
        if (QFileInfo(game.exePath).absoluteFilePath().compare(absolute, Qt::CaseInsensitive) == 0)
            return recordToMap(game);
    }
    return {};
}

QVariantList GameModel::recentGames(int limit) const
{
    QVector<GameRecord> recent;
    for (const auto &game : std::as_const(m_allGames)) {
        if (!game.hidden && game.lastPlayed > 0)
            recent.append(game);
    }
    std::sort(recent.begin(), recent.end(), [](const GameRecord &a, const GameRecord &b) {
        if (a.lastPlayed != b.lastPlayed)
            return a.lastPlayed > b.lastPlayed;
        return compareByName(a, b) < 0;
    });

    QVariantList result;
    const int capped = qMax(0, limit);
    for (int i = 0; i < recent.size() && i < capped; ++i)
        result.append(recordToMap(recent.at(i)));
    return result;
}
