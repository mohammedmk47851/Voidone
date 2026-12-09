#ifndef GAMEMODEL_H
#define GAMEMODEL_H

#include <QAbstractListModel>
#include <QProcess>
#include <QVariantList>
#include <QVariantMap>
#include "Database.h"

class GameModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(int totalCount READ totalCount NOTIFY countChanged)
    Q_PROPERTY(int favoriteCount READ favoriteCount NOTIFY countChanged)
    Q_PROPERTY(int hiddenCount READ hiddenCount NOTIFY countChanged)
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)
    Q_PROPERTY(QString searchText READ searchText WRITE setSearchText NOTIFY searchTextChanged)
    Q_PROPERTY(QString filterMode READ filterMode WRITE setFilterMode NOTIFY filterModeChanged)
    Q_PROPERTY(QString sortMode READ sortMode WRITE setSortMode NOTIFY sortModeChanged)

public:
    enum GameRoles {
        IdRole = Qt::UserRole + 1,
        NameRole,
        ExePathRole,
        IconPathRole,
        PlatformRole,
        SourceRole,
        WorkingDirRole,
        LaunchArgsRole,
        PlaySecondsRole,
        PlayCountRole,
        LastPlayedRole,
        FavoriteRole,
        HiddenRole
    };

    // Values carried by launchFailed(). Kept as plain integers so QML does not
    // depend on enum registration of a context property.
    enum LaunchFailure {
        InvalidPath = 1,
        MissingFile = 2,
        NotExecutable = 3,
        StartFailed = 4
    };

    explicit GameModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int totalCount() const;
    int favoriteCount() const;
    int hiddenCount() const;
    int revision() const { return m_revision; }

    QString searchText() const { return m_searchText; }
    void setSearchText(const QString &text);

    QString filterMode() const { return m_filterMode; }
    void setFilterMode(const QString &mode);

    QString sortMode() const { return m_sortMode; }
    void setSortMode(const QString &mode);

    Q_INVOKABLE void loadGamesFromDatabase();
    Q_INVOKABLE bool addNewGame(const QString &name, const QString &exePath, const QString &iconPath);
    Q_INVOKABLE QStringList suggestExecutables(const QString &folderPath) const;
    Q_INVOKABLE bool deleteGame(int id, int index);
    Q_INVOKABLE bool removeGame(int id);
    Q_INVOKABLE bool launchGame(const QString &exePath);
    Q_INVOKABLE void setFavorite(int id, bool favorite);
    Q_INVOKABLE void hideGame(int id, bool hidden);
    Q_INVOKABLE void updateLaunchOptions(int id, const QString &args, const QString &workingDir);
    Q_INVOKABLE QVariantMap getGameDetails(int id) const;
    Q_INVOKABLE QVariantMap findGameByPath(const QString &exePath) const;
    Q_INVOKABLE QVariantList recentGames(int limit) const;
    Q_INVOKABLE void filter(const QString &searchText);

signals:
    void countChanged();
    void revisionChanged();
    void searchTextChanged();
    void filterModeChanged();
    void sortModeChanged();
    void gameLaunched(int id);
    void launchFailed(int reason, const QString &detail);

private:
    void rebuildVisible();
    void bumpRevision();

    QVector<GameRecord> m_allGames;
    QVector<GameRecord> m_games;
    QString m_searchText;
    QString m_filterMode = QStringLiteral("all");
    QString m_sortMode = QStringLiteral("name");
    int m_revision = 0;
};

#endif // GAMEMODEL_H
