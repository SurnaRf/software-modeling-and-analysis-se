CREATE DATABASE RavelryDB;

USE RavelryDB;

CREATE TABLE [User] (
    UserId INT IDENTITY(1,1) PRIMARY KEY,
    Username NVARCHAR(50) NOT NULL UNIQUE,
    PasswordHash NVARCHAR(255) NOT NULL,
    FirstName NVARCHAR(50) NOT NULL,
    LastName NVARCHAR(50) NOT NULL,
    Email NVARCHAR(100) NOT NULL UNIQUE,
    Country NVARCHAR(50),
    SkillLevel NVARCHAR(50) CHECK (SkillLevel IN ('Beginner', 'Intermediate', 'Advanced', 'Expert')),
    IsDesigner BIT NOT NULL DEFAULT 0,
    RegisteredAt DATETIME NOT NULL DEFAULT GETDATE()
);

CREATE TABLE Category (
    CategoryId INT IDENTITY(1,1) PRIMARY KEY,
    CategoryName NVARCHAR(50) NOT NULL UNIQUE,
    CraftType NVARCHAR(20) NOT NULL CHECK (CraftType IN ('Knitting', 'Crochet', 'Other')),
    Description NVARCHAR(255)
);

CREATE TABLE Pattern (
    PatternId INT IDENTITY(1,1) PRIMARY KEY,
    DesignerId INT NOT NULL,
    CategoryId INT NOT NULL,
    Name NVARCHAR(100) NOT NULL,
    DifficultyLevel DECIMAL(3,1) NOT NULL CHECK (DifficultyLevel BETWEEN 1.0 AND 10.0),
    Price DECIMAL(5,2) NOT NULL DEFAULT 0.00 CHECK (Price >= 0),
    Currency CHAR(3) NOT NULL,
    NeedleSizeMM DECIMAL(4,2) CHECK (NeedleSizeMM > 0),
    DatePublished DATE NOT NULL DEFAULT GETDATE(),
    Description NVARCHAR(500),
    IsFree BIT NOT NULL DEFAULT 0,
    CONSTRAINT FK_Pattern_Designer FOREIGN KEY (DesignerId) REFERENCES [User](UserId),
    CONSTRAINT FK_Pattern_Category FOREIGN KEY (CategoryId) REFERENCES Category(CategoryId),
    CONSTRAINT CK_Pattern_FreeVsPrice CHECK ((IsFree = 1 AND Price = 0.00) OR (IsFree = 0 AND Price > 0.00))
);

CREATE TABLE Project (
    ProjectId INT IDENTITY(1,1) PRIMARY KEY,
    UserId INT NOT NULL,
    PatternId INT NOT NULL,
    ProjectName NVARCHAR(100) NOT NULL,
    Status NVARCHAR(20) NOT NULL DEFAULT 'In Progress' CHECK (Status IN ('In Progress', 'Finished', 'Frogged', 'Paused')),
    StartDate DATE NOT NULL DEFAULT GETDATE(),
    CompletionDate DATE NULL,
    Progress INT NOT NULL DEFAULT 0 CHECK (Progress BETWEEN 0 AND 100),
    CONSTRAINT FK_Project_User FOREIGN KEY (UserId) REFERENCES [User](UserId),
    CONSTRAINT FK_Project_Pattern FOREIGN KEY (PatternId) REFERENCES Pattern(PatternId), 
    CONSTRAINT CK_Project_Dates CHECK (CompletionDate IS NULL OR CompletionDate >= StartDate)
);

CREATE TABLE Review (
    ReviewId INT IDENTITY(1,1) PRIMARY KEY,
    UserId INT NOT NULL,
    PatternId INT NOT NULL,
    Rating INT NOT NULL CHECK (Rating BETWEEN 1 AND 5),
    Comment NVARCHAR(500),
    CreatedAt DATETIME NOT NULL DEFAULT GETDATE(),
    CONSTRAINT FK_Review_User FOREIGN KEY (UserId) REFERENCES [User](UserId),
    CONSTRAINT FK_Review_Pattern FOREIGN KEY (PatternId) REFERENCES Pattern(PatternId),
	UNIQUE (UserId, PatternId)
);

CREATE TABLE Yarn (
    YarnId INT IDENTITY(1,1) PRIMARY KEY,
    BrandName NVARCHAR(50) NOT NULL,
    YarnName NVARCHAR(50) NOT NULL,
    FiberContent NVARCHAR(50),
    Price DECIMAL(5,2) CHECK (Price >= 0),
    Grams INT NOT NULL CHECK (Grams > 0),
    Meters INT NOT NULL CHECK (Meters > 0),
    WeightCategory NVARCHAR(50)
);

CREATE TABLE Tag (
    TagId INT IDENTITY(1,1) PRIMARY KEY,
    TagName NVARCHAR(50) NOT NULL UNIQUE,
    Description NVARCHAR(255)
);

CREATE TABLE Favourites (
    UserId INT NOT NULL,
    PatternId INT NOT NULL,
    AddedAt DATETIME NOT NULL DEFAULT GETDATE(),
    CONSTRAINT PK_Favourites PRIMARY KEY (UserId, PatternId),
    CONSTRAINT FK_Favourites_User FOREIGN KEY (UserId) REFERENCES [User](UserId),
    CONSTRAINT FK_Favourites_Pattern FOREIGN KEY (PatternId) REFERENCES Pattern(PatternId)
);

CREATE TABLE ProjectYarn (
    ProjectId INT NOT NULL,
    YarnId INT NOT NULL,
    Colour NVARCHAR(50),
    Quantity INT NOT NULL CONSTRAINT CK_ProjectYarn_Qty CHECK (Quantity > 0),
    CONSTRAINT PK_ProjectYarn PRIMARY KEY (ProjectId, YarnId),
    CONSTRAINT FK_ProjectYarn_Project FOREIGN KEY (ProjectId) REFERENCES Project(ProjectId),
    CONSTRAINT FK_ProjectYarn_Yarn FOREIGN KEY (YarnId) REFERENCES Yarn(YarnId)
);

CREATE TABLE PatternYarn (
    PatternId INT NOT NULL,
    YarnId INT NOT NULL,
    SkeinsNeeded INT NOT NULL CHECK (SkeinsNeeded > 0),
    CONSTRAINT PK_PatternYarn PRIMARY KEY (PatternId, YarnId),
    CONSTRAINT FK_PatternYarn_Pattern FOREIGN KEY (PatternId) REFERENCES Pattern(PatternId),
    CONSTRAINT FK_PatternYarn_Yarn FOREIGN KEY (YarnId) REFERENCES Yarn(YarnId)
);

CREATE TABLE PatternTag (
    PatternId INT NOT NULL,
    TagId INT NOT NULL,
    CONSTRAINT PK_PatternTag PRIMARY KEY (PatternId, TagId),
    CONSTRAINT FK_PatternTag_Pattern FOREIGN KEY (PatternId) REFERENCES Pattern(PatternId),
    CONSTRAINT FK_PatternTag_Tag FOREIGN KEY (TagId) REFERENCES Tag(TagId)
);



CREATE TRIGGER trg_CompleteProjectOn100Percent
ON Project
AFTER INSERT, UPDATE
AS
BEGIN
    UPDATE Project
    SET Status = 'Finished',
        CompletionDate = GETDATE()
    WHERE Progress = 100
      AND Status != 'Finished';
END;
GO


CREATE FUNCTION fn_GetProjectTotalMeters (@ProjectId INT)
RETURNS INT
AS
BEGIN
    RETURN (
        SELECT ISNULL(SUM(ProjectYarn.Quantity * Yarn.Meters), 0)
        FROM ProjectYarn
        INNER JOIN Yarn ON ProjectYarn.YarnId = Yarn.YarnId
        WHERE ProjectYarn.ProjectId = @ProjectId
    );
END;
GO

CREATE PROCEDURE sp_SearchPatterns
    @CraftType NVARCHAR(20),
    @MaxDifficulty DECIMAL(3,1)
AS
BEGIN
    SELECT p.PatternId, 
		   p.Name AS PatternName, 
		   u.Username AS Designer,
           c.CategoryName, 
		   p.DifficultyLevel, 
		   p.Price, 
		   p.Currency,
		   p.IsFree
    FROM Pattern p
    INNER JOIN [User] u ON p.DesignerId = u.UserId
    INNER JOIN Category c ON p.CategoryId = c.CategoryId
    WHERE c.CraftType = @CraftType AND p.DifficultyLevel <= @MaxDifficulty
    ORDER BY p.DifficultyLevel ASC;
END;
GO

INSERT INTO [User] (Username, PasswordHash, FirstName, LastName, Email, Country, SkillLevel, IsDesigner)
VALUES 
('elena_knits', 'hash_11111', 'Elena', 'Petrova', 'elena.petrova@example.com', 'Bulgaria', 'Expert', 1),
('nordic_wool', 'hash_22222', 'Astrid', 'Larsen', 'astrid.larsen@example.com', 'Norway', 'Expert', 1),
('cozy_loops', 'hash_33333', 'Hannah', 'Miller', 'hannah.miller@example.com', 'United Kingdom', 'Advanced', 1),
('mariya_craft', 'hash_44444', 'Maria', 'Ivanova', 'maria.ivanova@example.com', 'Bulgaria', 'Intermediate', 0),
('john_stitch', 'hash_55555', 'John', 'Carter', 'john.carter@example.com', 'United States', 'Beginner', 0),
('sofia_yarns', 'hash_66666', 'Sofia', 'Dimitrova', 'sofia.dimitrova@example.com', 'Germany', 'Advanced', 0),
('claire_crochet', 'hash_77777', 'Claire', 'Dupont', 'claire.dupont@example.com', 'France', 'Intermediate', 0),
('liam_maker', 'hash_88888', 'Liam', 'OConnor', 'liam.oconnor@example.com', 'Ireland', 'Beginner', 0);

INSERT INTO Category (CategoryName, CraftType, Description)
VALUES 
('Sweaters & Cardigans', 'Knitting', 'Knitted garments for upper body'),
('Hats & Scarves', 'Knitting', 'Warm winter headwear and neck accessories'),
('Socks & Mittens', 'Knitting', 'Small circumference accessories'),
('Amigurumi Toys', 'Crochet', 'Stuffed crocheted creatures and dolls'),
('Blankets & Throws', 'Crochet', 'Home decor blankets and afghans');

INSERT INTO Tag (TagName, Description)
VALUES 
('Seamless', 'Knitted in the round without sewing seams'),
('Winter', 'Warm projects suitable for cold weather'),
('Beginner-Friendly', 'Easy construction with basic stitches'),
('Cables', 'Textured twisted stitch patterns'),
('Amigurumi', '3D crocheted stuffed toys'),
('Colorwork', 'Stranded or intarsia multi-color designs');

INSERT INTO Yarn (BrandName, YarnName, FiberContent, Price, Grams, Meters, WeightCategory)
VALUES 
('Drops', 'Lima', '65% Wool, 35% Alpaca', 6.50, 50, 100, 'DK'),
('Drops', 'Air', '65% Alpaca, 28% Polyamide, 7% Wool', 9.20, 50, 150, 'Aran'),
('Malabrigo', 'Rios', '100% Merino Wool', 24.00, 100, 192, 'Worsted'),
('YarnArt', 'Jeans', '55% Cotton, 45% Acrylic', 3.80, 50, 160, 'Sport'),
('Alize', 'Lanagold', '49% Wool, 51% Acrylic', 5.50, 100, 240, 'Worsted'),
('Cascade', 'Heritage', '75% Merino Wool, 25% Nylon', 14.50, 100, 400, 'Fingering');

INSERT INTO Pattern (DesignerId, CategoryId, Name, DifficultyLevel, Price, Currency, NeedleSizeMM, DatePublished, Description, IsFree)
VALUES 
(1, 1, 'Rhodope Winter Sweater', 6.5, 12.00, 'EUR', 4.50, '2026-01-15', 'Warm traditional colorwork yoke sweater', 0),
(1, 2, 'Quick City Ribbed Beanie', 2.0, 0.00, 'EUR', 4.00, '2026-02-10', 'Fast and stretchy everyday ribbed hat', 1),
(3, 4, 'Little Bear Toby', 3.5, 8.50, 'GBP', 3.00, '2026-03-05', 'Cute crocheted teddy bear with cotton yarn', 0),
(2, 1, 'Nordic Fjord Cardigan', 7.5, 15.00, 'EUR', 5.00, '2026-01-20', 'Classic Scandinavian cardigan with braided cables', 0),
(3, 5, 'Snowflake Holiday Blanket', 4.5, 0.00, 'USD', 4.50, '2026-04-01', 'Cozy textured granny square throw blanket', 1),
(2, 3, 'Alpine Wool Hiking Socks', 5.0, 6.00, 'EUR', 2.50, '2026-05-12', 'Durable cuff-down socks with reinforced heel', 0);

INSERT INTO PatternTag (PatternId, TagId)
VALUES 
(1, 1), (1, 2), (1, 6),
(2, 2), (2, 3),
(3, 3), (3, 5),
(4, 2), (4, 4),
(5, 3),
(6, 1), (6, 2);

INSERT INTO PatternYarn (PatternId, YarnId, SkeinsNeeded)
VALUES 
(1, 1, 10),
(2, 5, 1),
(3, 4, 2),
(4, 2, 9),
(5, 3, 6),
(6, 6, 1);

INSERT INTO Project (UserId, PatternId, ProjectName, Status, StartDate, CompletionDate, Progress)
VALUES 
(4, 1, 'My Burgundy Winter Sweater', 'Finished', '2026-02-01', '2026-03-10', 100),
(5, 2, 'First Ever Beanie', 'Finished', '2026-02-15', '2026-02-20', 100),
(6, 4, 'Gift Cardigan for Mom', 'In Progress', '2026-05-01', NULL, 65),
(7, 3, 'Teddy Bear for Nephew', 'Finished', '2026-04-10', '2026-04-25', 100),
(4, 5, 'Living Room Sofa Throw', 'Paused', '2026-06-01', NULL, 30),
(6, 1, 'Second Rhodope Sweater', 'Finished', '2026-07-01', '2026-08-15', 100),
(8, 2, 'Weekend Beanie Practice', 'Frogged', '2026-03-10', NULL, 20),
(7, 6, 'Cozy Cabin Socks', 'In Progress', '2026-09-05', NULL, 80);

INSERT INTO ProjectYarn (ProjectId, YarnId, Colour, Quantity)
VALUES 
(1, 1, 'Deep Burgundy', 11),
(2, 5, 'Charcoal Grey', 1),
(3, 2, 'Natural Ecru', 9),
(4, 4, 'Warm Brown', 2),
(5, 3, 'Forest Green', 6),
(6, 1, 'Navy Blue', 10),
(7, 5, 'Mustard Yellow', 1),
(8, 6, 'Heather Oatmeal', 1);

INSERT INTO Review (UserId, PatternId, Rating, Comment, CreatedAt)
VALUES 
(4, 1, 5, 'Amazing pattern, the colorwork chart is super easy to follow!', '2026-03-12'),
(5, 2, 5, 'Finished it in two evenings. Great project for beginners.', '2026-02-22'),
(6, 4, 4, 'Gorgeous cardigan design, though the cable rows need focus.', '2026-05-15'),
(7, 3, 5, 'The teddy bear turned out adorable!', '2026-04-26'),
(6, 1, 5, 'Knitted this a second time in navy blue, fits perfectly.', '2026-08-18'),
(8, 5, 4, 'Very relaxing crochet stitches for watching TV.', '2026-06-20'),
(4, 6, 5, 'Best heel construction I have ever tried.', '2026-09-25');

INSERT INTO Favourites (UserId, PatternId, AddedAt)
VALUES 
(4, 1, '2026-01-25'),
(4, 4, '2026-02-14'),
(5, 2, '2026-02-12'),
(6, 4, '2026-04-20'),
(7, 3, '2026-04-02'),
(7, 5, '2026-05-10'),
(8, 1, '2026-06-15'),
(8, 6, '2026-07-03');

USE RavelryDB;
GO

INSERT INTO [User]
(Username, PasswordHash, FirstName, LastName, Email, Country, SkillLevel, IsDesigner)
VALUES
('threadandtea', 'hash_90001', 'Isabella', 'Reed', 'isabella.reed@example.com', 'United States', 'Advanced', 1),
('woolly_wonders', 'hash_90002', 'Freya', 'Johansen', 'freya.johansen@example.com', 'Denmark', 'Expert', 1),
('stitchbystitch', 'hash_90003', 'Nina', 'Kovac', 'nina.kovac@example.com', 'Croatia', 'Intermediate', 1),
('pixelpurls', 'hash_90004', 'Oliver', 'Brown', 'oliver.brown@example.com', 'United Kingdom', 'Advanced', 1),
('crafty_mila', 'hash_90005', 'Mila', 'Georgieva', 'mila.georgieva@example.com', 'Bulgaria', 'Beginner', 0),
('loopdreamer', 'hash_90006', 'Emma', 'Wilson', 'emma.wilson@example.com', 'Canada', 'Intermediate', 0),
('knit_nomad', 'hash_90007', 'Lukas', 'Weber', 'lukas.weber@example.com', 'Germany', 'Advanced', 0),
('petal_purls', 'hash_90008', 'Chloe', 'Martin', 'chloe.martin@example.com', 'France', 'Beginner', 0),
('yarnatlas', 'hash_90009', 'Ava', 'Murphy', 'ava.murphy@example.com', 'Ireland', 'Intermediate', 0),
('hooked_on_hobbies', 'hash_90010', 'Sofia', 'Rossi', 'sofia.rossi@example.com', 'Italy', 'Advanced', 0),
('slow_stitches', 'hash_90011', 'Maya', 'Nikolova', 'maya.nikolova@example.com', 'Bulgaria', 'Intermediate', 0),
('the_cozy_loop', 'hash_90012', 'Noah', 'Andersen', 'noah.andersen@example.com', 'Sweden', 'Beginner', 0);
GO

INSERT INTO Category (CategoryName, CraftType, Description)
VALUES
('Shawls & Wraps', 'Knitting', 'Scarves, shawls and lightweight wraps'),
('Baby Clothes', 'Knitting', 'Knitted garments and accessories for babies'),
('Bags & Pouches', 'Crochet', 'Crocheted bags, purses and small pouches'),
('Home Accessories', 'Crochet', 'Baskets, cushions and decorative home items'),
('Amigurumi Animals', 'Crochet', 'Crocheted animal toys and figures');
GO

INSERT INTO Tag (TagName, Description)
VALUES
('Lace', 'Openwork lace stitch patterns'),
('One-Skein', 'Projects designed to use one skein of yarn'),
('Top-Down', 'Garments worked from the top down'),
('Baby', 'Projects designed for babies and young children'),
('Home Decor', 'Decorative and practical items for the home'),
('Scrap Yarn', 'Projects suitable for leftover yarn');
GO

INSERT INTO Yarn
(BrandName, YarnName, FiberContent, Price, Grams, Meters, WeightCategory)
VALUES
('DMC', 'Natura Just Cotton', '100% Cotton', 4.20, 50, 155, 'Sport'),
('Katia', 'Merino Baby', '100% Merino Wool', 7.80, 50, 110, 'DK'),
('Scheepjes', 'Catona', '100% Mercerized Cotton', 3.60, 50, 125, 'Sport'),
('Rico Design', 'Creative Chenillove', '100% Polyester', 5.90, 100, 100, 'Bulky'),
('Hobbii', 'Friends Wool', '100% Wool', 6.50, 50, 100, 'DK'),
('Sandnes Garn', 'Sunday', '100% Merino Wool', 8.90, 50, 235, 'Fingering'),
('Lion Brand', 'Mandala', '100% Acrylic', 9.50, 150, 590, 'DK'),
('Paintbox Yarns', 'Cotton Aran', '100% Cotton', 3.10, 50, 85, 'Aran'),
('Drops', 'Belle', '53% Cotton, 33% Viscose, 14% Linen', 4.70, 50, 120, 'DK'),
('Alize', 'Puffy Fine', '100% Micro Polyester', 4.40, 100, 440, 'Super Bulky');
GO


INSERT INTO Pattern
(DesignerId, CategoryId, Name, DifficultyLevel, Price, Currency,
 NeedleSizeMM, DatePublished, Description, IsFree)
VALUES
(9, 6, 'Autumn Mist Shawl', 5.0, 7.50, 'USD', 4.00, '2026-01-28',
 'A lightweight triangular shawl with a simple lace border', 0),

(10, 7, 'Little Cloud Baby Cardigan', 4.0, 0.00, 'EUR', 3.50, '2026-02-18',
 'A soft top-down cardigan for babies', 1),

(11, 8, 'Everyday Market Tote', 3.0, 5.00, 'EUR', 4.00, '2026-03-14',
 'A sturdy reusable crochet market bag', 0),

(12, 9, 'Woven-look Storage Basket', 4.5, 6.00, 'GBP', 5.00, '2026-04-08',
 'A firm basket for organizing craft supplies', 0),

(9, 10, 'Sleepy Fox Amigurumi', 3.5, 0.00, 'EUR', 2.75, '2026-04-22',
 'A small fox toy with simple embroidered details', 1),

(10, 6, 'Blueberry Lace Wrap', 7.0, 9.00, 'EUR', 3.75, '2026-05-06',
 'An airy rectangular wrap with repeating lace motifs', 0),

(11, 7, 'Tiny Steps Baby Bonnet', 2.5, 4.50, 'USD', 3.00, '2026-05-19',
 'A beginner-friendly knitted bonnet for babies', 0),

(12, 8, 'Weekend Crossbody Bag', 6.0, 8.00, 'EUR', 4.50, '2026-06-11',
 'A lined crochet bag with a textured flap', 0),

(9, 9, 'Soft Cloud Cushion', 3.0, 0.00, 'GBP', 6.00, '2026-07-02',
 'A quick cushion cover using chunky yarn', 1),

(10, 10, 'Woodland Hedgehog', 5.5, 7.00, 'EUR', 2.50, '2026-07-21',
 'A detailed amigurumi hedgehog with textured spines', 0),

(11, 6, 'Golden Hour Scarf', 2.0, 0.00, 'USD', 5.00, '2026-08-03',
 'A simple scarf suitable for a first knitting project', 1),

(12, 7, 'Nordic Baby Vest', 6.5, 10.00, 'EUR', 3.50, '2026-08-26',
 'A colorwork vest with a clean Scandinavian motif', 0),

(9, 8, 'Granny Square Pouch', 2.5, 3.50, 'GBP', 3.50, '2026-09-12',
 'A small pouch made from classic granny squares', 0),

(10, 9, 'Cozy Round Floor Basket', 5.0, 0.00, 'EUR', 7.00, '2026-10-05',
 'A large practical basket for yarn storage', 1);
GO


INSERT INTO PatternYarn (PatternId, YarnId, SkeinsNeeded)
VALUES
(7, 15, 3),
(8, 10, 3),
(9, 7, 4),
(10, 8, 3),
(11, 9, 2),
(12, 15, 4),
(13, 10, 2),
(14, 8, 5),
(15, 16, 3),
(16, 9, 3),
(17, 14, 2),
(18, 11, 5),
(19, 7, 2),
(20, 16, 5);
GO


INSERT INTO PatternTag (PatternId, TagId)
VALUES
(7, 7), (7, 2),
(8, 10), (8, 9),
(9, 3), (9, 8),
(10, 11), (10, 5),
(11, 10), (11, 3),
(12, 7), (12, 1),
(13, 10), (13, 3),
(14, 5), (14, 8),
(15, 11), (15, 5),
(16, 10), (16, 9),
(17, 2), (17, 3),
(18, 9), (18, 6),
(19, 8), (19, 6),
(20, 5), (20, 11);
GO

INSERT INTO Project
(UserId, PatternId, ProjectName, Status, StartDate, CompletionDate, Progress)
VALUES
(9, 7, 'Autumn Shawl in Sage', 'Finished', '2026-01-30', '2026-03-12', 100),
(5, 8, 'First Baby Cardigan', 'Finished', '2026-02-20', '2026-03-18', 100),
(10, 9, 'Market Tote for Shopping', 'In Progress', '2026-03-20', NULL, 72),
(11, 10, 'Basket for My Yarn', 'Finished', '2026-04-12', '2026-05-02', 100),
(12, 11, 'Fox for My Niece', 'Finished', '2026-04-25', '2026-05-08', 100),
(13, 12, 'Blueberry Wrap', 'In Progress', '2026-05-10', NULL, 55),
(14, 13, 'Baby Bonnet Gift', 'Finished', '2026-05-22', '2026-06-03', 100),
(15, 14, 'Summer Crossbody', 'Paused', '2026-06-15', NULL, 45),
(16, 15, 'Cushion for Reading Corner', 'Finished', '2026-07-05', '2026-07-19', 100),
(17, 16, 'Hedgehog Toy', 'In Progress', '2026-07-25', NULL, 68),
(18, 17, 'Golden Hour Scarf', 'Finished', '2026-08-05', '2026-08-16', 100),
(19, 18, 'Nordic Vest for Winter', 'In Progress', '2026-09-01', NULL, 35),
(20, 19, 'Granny Square Coin Pouch', 'Finished', '2026-09-15', '2026-09-20', 100),
(9, 20, 'Large Yarn Basket', 'In Progress', '2026-10-08', NULL, 80),

(4, 7, 'A Gift Shawl for Mom', 'Finished', '2026-02-05', '2026-03-25', 100),
(5, 9, 'Blue Cotton Tote', 'Frogged', '2026-03-01', NULL, 15),
(6, 17, 'Easy Autumn Scarf', 'Finished', '2026-08-10', '2026-08-22', 100),
(7, 15, 'Second Fox Toy', 'In Progress', '2026-07-12', NULL, 90),
(8, 14, 'Crochet Bag Practice', 'Paused', '2026-06-20', NULL, 25),
(10, 18, 'Baby Vest for a Friend', 'Finished', '2026-09-10', '2026-10-18', 100),
(11, 16, 'Hedgehog for Collection', 'Frogged', '2026-08-01', NULL, 30),
(12, 12, 'Lace Wrap in Blue', 'Finished', '2026-05-15', '2026-07-10', 100),
(13, 10, 'Storage Basket Set', 'In Progress', '2026-04-15', NULL, 60),
(14, 17, 'Warm Scarf for School', 'Finished', '2026-08-18', '2026-09-02', 100),
(15, 19, 'Small Granny Pouch', 'Finished', '2026-09-20', '2026-10-01', 100),
(16, 8, 'Cream Baby Cardigan', 'In Progress', '2026-02-25', NULL, 85),
(17, 13, 'Tiny Bonnet in Pink', 'Finished', '2026-06-01', '2026-06-14', 100),
(18, 20, 'Basket for Craft Room', 'Paused', '2026-10-12', NULL, 40),
(19, 7, 'Lace Shawl Practice', 'Finished', '2026-02-12', '2026-04-05', 100),
(20, 9, 'Market Bag in Natural', 'Finished', '2026-03-28', '2026-04-20', 100),
(4, 18, 'Baby Vest for Cousin', 'In Progress', '2026-09-15', NULL, 50),
(6, 16, 'A Hedgehog for My Desk', 'Finished', '2026-07-30', '2026-08-21', 100);
GO


INSERT INTO ProjectYarn (ProjectId, YarnId, Colour, Quantity)
VALUES
(9, 15, 'Sage Green', 3),
(10, 10, 'Cloud White', 3),
(11, 7, 'Terracotta', 4),
(12, 8, 'Natural Beige', 3),
(13, 9, 'Rust Orange', 2),
(14, 15, 'Dusty Blue', 4),
(15, 10, 'Blush Pink', 2),
(16, 8, 'Cream', 5),
(17, 16, 'Warm Grey', 3),
(18, 9, 'Mustard', 3),
(19, 14, 'Forest Green', 2),
(20, 11, 'Oatmeal', 5),
(21, 7, 'Lavender', 2),
(22, 16, 'Natural', 5),
(23, 15, 'Moss Green', 3),
(24, 7, 'Ocean Blue', 4),
(25, 9, 'Golden Yellow', 2),
(26, 14, 'Rust', 2),
(27, 16, 'Charcoal', 3),
(28, 8, 'Soft Pink', 2),
(29, 11, 'Navy', 5),
(30, 9, 'Sky Blue', 4),
(31, 8, 'Sand', 3),
(32, 14, 'Cream', 2),
(33, 7, 'Lilac', 2),
(34, 10, 'Ivory', 3),
(35, 15, 'Petrol Blue', 4),
(36, 11, 'Warm Beige', 2),
(37, 9, 'Rose', 2),
(38, 16, 'Stone', 3),
(39, 8, 'Olive', 3),
(40, 14, 'Silver Grey', 2);
GO

INSERT INTO Favourites (UserId, PatternId, AddedAt)
VALUES
(9, 7, '2026-01-29'),
(9, 12, '2026-05-08'),
(9, 17, '2026-08-04'),

(10, 8, '2026-02-19'),
(10, 14, '2026-06-12'),
(10, 20, '2026-10-06'),

(11, 9, '2026-03-15'),
(11, 15, '2026-07-03'),
(11, 19, '2026-09-13'),

(12, 10, '2026-04-09'),
(12, 16, '2026-07-22'),
(12, 18, '2026-08-27'),

(13, 11, '2026-04-23'),
(13, 7, '2026-02-01'),
(13, 13, '2026-05-20'),

(14, 12, '2026-05-07'),
(14, 18, '2026-08-29'),
(14, 9, '2026-03-22'),

(15, 13, '2026-05-21'),
(15, 19, '2026-09-14'),
(15, 10, '2026-04-13'),

(16, 14, '2026-06-13'),
(16, 20, '2026-10-07'),
(16, 8, '2026-02-21'),

(17, 15, '2026-07-04'),
(17, 11, '2026-08-04'),
(17, 7, '2026-01-31'),

(18, 16, '2026-07-23'),
(18, 12, '2026-05-09'),
(18, 9, '2026-03-23'),

(19, 17, '2026-08-05'),
(19, 13, '2026-05-22'),
(19, 10, '2026-04-14'),

(20, 18, '2026-08-28'),
(20, 14, '2026-06-14'),
(20, 11, '2026-04-24');
GO

INSERT INTO Review (UserId, PatternId, Rating, Comment, CreatedAt)
VALUES
(9, 7, 5, 'Beautiful shawl with a very clear lace pattern.', '2026-03-14'),
(10, 8, 5, 'Perfect baby cardigan for a first garment project.', '2026-03-20'),
(11, 9, 4, 'Sturdy bag and easy to customize.', '2026-04-02'),
(12, 10, 5, 'Very useful basket and enjoyable to crochet.', '2026-05-05'),
(13, 11, 5, 'The fox is adorable and the instructions are clear.', '2026-05-10'),
(14, 12, 4, 'Lovely wrap, although some rows require concentration.', '2026-06-15'),
(15, 13, 5, 'A quick and cute baby bonnet pattern.', '2026-06-20'),
(16, 14, 4, 'Great bag pattern with a practical design.', '2026-07-01'),
(17, 15, 5, 'The cushion looks wonderful in chunky yarn.', '2026-07-25'),
(18, 16, 4, 'The hedgehog is fun to make and has nice details.', '2026-08-02'),
(19, 17, 5, 'A simple scarf pattern that works beautifully.', '2026-08-18'),
(20, 18, 3, 'Nice design but the colorwork was challenging.', '2026-09-05'),
(9, 19, 5, 'A lovely little pouch and a great use for leftover yarn.', '2026-09-18'),
(10, 20, 4, 'A practical basket with a clean finished look.', '2026-10-10'),
(11, 7, 4, 'The lace details make this shawl special.', '2026-03-28'),
(12, 8, 5, 'Soft and comfortable cardigan for a baby.', '2026-04-01'),
(13, 9, 3, 'The bag turned out well but took longer than expected.', '2026-04-15'),
(14, 10, 5, 'A great storage solution for my craft supplies.', '2026-05-20'),
(15, 11, 4, 'Cute project and good instructions.', '2026-06-01'),
(16, 12, 5, 'One of my favorite knitting patterns so far.', '2026-06-25');
GO

SELECT 'User' AS TableName, COUNT(*) AS RecordCount FROM [User]
UNION ALL
SELECT 'Category', COUNT(*) FROM Category
UNION ALL
SELECT 'Tag', COUNT(*) FROM Tag
UNION ALL
SELECT 'Yarn', COUNT(*) FROM Yarn
UNION ALL
SELECT 'Pattern', COUNT(*) FROM Pattern
UNION ALL
SELECT 'Project', COUNT(*) FROM Project
UNION ALL
SELECT 'ProjectYarn', COUNT(*) FROM ProjectYarn
UNION ALL
SELECT 'PatternYarn', COUNT(*) FROM PatternYarn
UNION ALL
SELECT 'PatternTag', COUNT(*) FROM PatternTag
UNION ALL
SELECT 'Review', COUNT(*) FROM Review
UNION ALL
SELECT 'Favourites', COUNT(*) FROM Favourites;