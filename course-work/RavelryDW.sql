CREATE DATABASE RavelryDW;
GO

USE RavelryDW;
GO 

CREATE TABLE Dim_Date (
    DateKey INT PRIMARY KEY,
    FullDate DATE NOT NULL,
    [Year] INT NOT NULL,
    [Quarter] INT NOT NULL,
    [Month] INT NOT NULL,
    MonthName NVARCHAR(20) NOT NULL,
    [Day] INT NOT NULL
);

CREATE TABLE Dim_User (
    UserKey INT IDENTITY(1,1) PRIMARY KEY,
    UserId INT NOT NULL,
    Username NVARCHAR(50) NOT NULL,
    Country NVARCHAR(100),
    SkillLevel NVARCHAR(20),
    IsDesigner BIT NOT NULL
);

CREATE TABLE Dim_Pattern (
    PatternKey INT IDENTITY(1,1) PRIMARY KEY,
    PatternId INT NOT NULL,
    PatternName NVARCHAR(150) NOT NULL,
    CategoryName NVARCHAR(100),
    CraftType NVARCHAR(20),
    DifficultyLevel DECIMAL(3,1),
    Price DECIMAL(10,2),
    Currency CHAR(3),
    IsFree BIT NOT NULL,
    DesignerUsername NVARCHAR(50)
);

CREATE TABLE Dim_Yarn (
    YarnKey INT IDENTITY(1,1) PRIMARY KEY,
    YarnId INT NOT NULL,
    BrandName NVARCHAR(100),
    YarnName NVARCHAR(100),
    FiberContent NVARCHAR(200),
    WeightCategory NVARCHAR(50),
    GramsPerSkein INT,
    MetersPerSkein INT,
    PricePerSkein DECIMAL(10,2)
);

CREATE TABLE Dim_ProjectStatus (
    StatusKey INT IDENTITY(1,1) PRIMARY KEY,
    StatusName NVARCHAR(30) NOT NULL,
    IsCompletedFlag BIT NOT NULL
);

CREATE TABLE Dim_ActivityType (
    ActivityTypeKey INT IDENTITY(1,1) PRIMARY KEY,
    ActivityTypeName NVARCHAR(30) NOT NULL
);


CREATE TABLE Fact_Projects (
    ProjectFactId INT IDENTITY(1,1) PRIMARY KEY,
    StartDateKey INT NOT NULL,
    CompletionDateKey INT NULL,
    UserKey INT NOT NULL,
    PatternKey INT NOT NULL,
    StatusKey INT NOT NULL,
    ProjectCount INT NOT NULL DEFAULT 1,
    ProgressPercent INT NOT NULL,
    DurationDays INT NULL,
    FOREIGN KEY (StartDateKey) REFERENCES Dim_Date(DateKey),
    FOREIGN KEY (CompletionDateKey) REFERENCES Dim_Date(DateKey),
    FOREIGN KEY (UserKey) REFERENCES Dim_User(UserKey),
    FOREIGN KEY (PatternKey) REFERENCES Dim_Pattern(PatternKey),
    FOREIGN KEY (StatusKey) REFERENCES Dim_ProjectStatus(StatusKey)
);

CREATE TABLE Fact_YarnUsage (
    YarnUsageFactId INT IDENTITY(1,1) PRIMARY KEY,
    StartDateKey INT NOT NULL,
    UserKey INT NOT NULL,
    PatternKey INT NOT NULL,
    YarnKey INT NOT NULL,
    SkeinsQuantity INT NOT NULL,
    TotalMetersUsed INT NOT NULL,
    TotalGramsUsed INT NOT NULL,
    FOREIGN KEY (StartDateKey) REFERENCES Dim_Date(DateKey),
    FOREIGN KEY (UserKey) REFERENCES Dim_User(UserKey),
    FOREIGN KEY (PatternKey) REFERENCES Dim_Pattern(PatternKey),
    FOREIGN KEY (YarnKey) REFERENCES Dim_Yarn(YarnKey)
);

CREATE TABLE Fact_PatternEngagement (
    EngagementFactId INT IDENTITY(1,1) PRIMARY KEY,
    ActivityDateKey INT NOT NULL,
    UserKey INT NOT NULL,
    PatternKey INT NOT NULL,
    ActivityTypeKey INT NOT NULL,
    Rating INT NULL,
    ReviewCount INT NOT NULL DEFAULT 0,
    FavouriteCount INT NOT NULL DEFAULT 0,
    FOREIGN KEY (ActivityDateKey) REFERENCES Dim_Date(DateKey),
    FOREIGN KEY (UserKey) REFERENCES Dim_User(UserKey),
    FOREIGN KEY (PatternKey) REFERENCES Dim_Pattern(PatternKey),
    FOREIGN KEY (ActivityTypeKey) REFERENCES Dim_ActivityType(ActivityTypeKey)
);


INSERT INTO Dim_Date (
    DateKey,
    FullDate,
    [Year],
    [Quarter],
    [Month],
    MonthName,
    [Day]
)
SELECT
    YEAR(D.FullDate) * 10000
        + MONTH(D.FullDate) * 100
        + DAY(D.FullDate),
    D.FullDate,
    YEAR(D.FullDate),
    DATEPART(QUARTER, D.FullDate),
    MONTH(D.FullDate),
    DATENAME(MONTH, D.FullDate),
    DAY(D.FullDate)
FROM (
    SELECT CAST(StartDate AS DATE) AS FullDate
    FROM RavelryDB.dbo.Project

    UNION

    SELECT CAST(CompletionDate AS DATE)
    FROM RavelryDB.dbo.Project
    WHERE CompletionDate IS NOT NULL

    UNION

    SELECT CAST(CreatedAt AS DATE)
    FROM RavelryDB.dbo.Review

    UNION

    SELECT CAST(AddedAt AS DATE)
    FROM RavelryDB.dbo.Favourites
) AS D;

INSERT INTO Dim_User (UserId, Username, Country, SkillLevel, IsDesigner)
SELECT UserId, Username, Country, SkillLevel, IsDesigner
FROM RavelryDB.dbo.[User];

INSERT INTO Dim_Pattern (
    PatternId, PatternName, CategoryName, CraftType,
    DifficultyLevel, Price, Currency, IsFree, DesignerUsername
)
SELECT
    p.PatternId,
    p.Name,
    c.CategoryName,
    c.CraftType,
    p.DifficultyLevel,
    p.Price,
    p.Currency,
    p.IsFree,
    u.Username
FROM RavelryDB.dbo.Pattern p
LEFT JOIN RavelryDB.dbo.Category c ON p.CategoryId = c.CategoryId
LEFT JOIN RavelryDB.dbo.[User] u ON p.DesignerId = u.UserId;

INSERT INTO Dim_Yarn (
    YarnId, BrandName, YarnName, FiberContent,
    WeightCategory, GramsPerSkein, MetersPerSkein, PricePerSkein
)
SELECT
    YarnId, BrandName, YarnName, FiberContent,
    WeightCategory, Grams, Meters, Price
FROM RavelryDB.dbo.Yarn;

INSERT INTO Dim_ProjectStatus (StatusName, IsCompletedFlag)
VALUES
    ('In Progress', 0),
    ('Finished', 1),
    ('Frogged', 0),
    ('Paused', 0);

INSERT INTO Dim_ActivityType (ActivityTypeName)
VALUES
    ('Review'),
    ('Favourite');


INSERT INTO Fact_Projects (
    StartDateKey,
    CompletionDateKey,
    UserKey,
    PatternKey,
    StatusKey,
    ProjectCount,
    ProgressPercent,
    DurationDays
)
SELECT
    YEAR(p.StartDate) * 10000 + MONTH(p.StartDate) * 100 + DAY(p.StartDate),
    YEAR(p.CompletionDate) * 10000 + MONTH(p.CompletionDate) * 100 + DAY(p.CompletionDate),
    du.UserKey,
    dp.PatternKey,
    ds.StatusKey,
    1,
    p.Progress,
    DATEDIFF(DAY, p.StartDate, p.CompletionDate)
FROM RavelryDB.dbo.Project p
JOIN Dim_User du ON p.UserId = du.UserId
JOIN Dim_Pattern dp ON p.PatternId = dp.PatternId
JOIN Dim_ProjectStatus ds ON p.Status = ds.StatusName;

INSERT INTO Fact_YarnUsage (
    StartDateKey,
    UserKey,
    PatternKey,
    YarnKey,
    SkeinsQuantity,
    TotalMetersUsed,
    TotalGramsUsed
)
SELECT
    YEAR(p.StartDate) * 10000 + MONTH(p.StartDate) * 100 + DAY(p.StartDate),
    du.UserKey,
    dp.PatternKey,
    dy.YarnKey,
    py.Quantity,
    py.Quantity * y.Meters,
    py.Quantity * y.Grams
FROM RavelryDB.dbo.ProjectYarn py
JOIN RavelryDB.dbo.Project p ON py.ProjectId = p.ProjectId
JOIN RavelryDB.dbo.Yarn y ON py.YarnId = y.YarnId
JOIN Dim_User du ON p.UserId = du.UserId
JOIN Dim_Pattern dp ON p.PatternId = dp.PatternId
JOIN Dim_Yarn dy ON y.YarnId = dy.YarnId;

INSERT INTO Fact_PatternEngagement (
    ActivityDateKey,
    UserKey,
    PatternKey,
    ActivityTypeKey,
    Rating,
    ReviewCount,
    FavouriteCount
)
SELECT
    YEAR(r.CreatedAt) * 10000 + MONTH(r.CreatedAt) * 100 + DAY(r.CreatedAt),
    du.UserKey,
    dp.PatternKey,
    dat.ActivityTypeKey,
    r.Rating,
    1,
    0
FROM RavelryDB.dbo.Review r
JOIN Dim_User du ON r.UserId = du.UserId
JOIN Dim_Pattern dp ON r.PatternId = dp.PatternId
JOIN Dim_ActivityType dat ON dat.ActivityTypeName = 'Review'

UNION ALL

SELECT
    YEAR(f.AddedAt) * 10000 + MONTH(f.AddedAt) * 100 + DAY(f.AddedAt),
    du.UserKey,
    dp.PatternKey,
    dat.ActivityTypeKey,
    NULL,
    0,
    1
FROM RavelryDB.dbo.Favourites f
JOIN Dim_User du ON f.UserId = du.UserId
JOIN Dim_Pattern dp ON f.PatternId = dp.PatternId
JOIN Dim_ActivityType dat ON dat.ActivityTypeName = 'Favourite';

GO


SELECT 'Dim_Date' AS TableName, COUNT(*) AS Records FROM Dim_Date
UNION ALL
SELECT 'Dim_User', COUNT(*) FROM Dim_User
UNION ALL
SELECT 'Dim_Pattern', COUNT(*) FROM Dim_Pattern
UNION ALL
SELECT 'Dim_Yarn', COUNT(*) FROM Dim_Yarn
UNION ALL
SELECT 'Dim_ProjectStatus', COUNT(*) FROM Dim_ProjectStatus
UNION ALL
SELECT 'Dim_ActivityType', COUNT(*) FROM Dim_ActivityType
UNION ALL
SELECT 'Fact_Projects', COUNT(*) FROM Fact_Projects
UNION ALL
SELECT 'Fact_YarnUsage', COUNT(*) FROM Fact_YarnUsage
UNION ALL
SELECT 'Fact_PatternEngagement', COUNT(*) FROM Fact_PatternEngagement;