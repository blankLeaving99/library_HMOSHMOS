-- 在在线图书馆管理系统 数据库初始化脚本（升级版）
-- 使用方法: mysql -u root -p --default-character-set=utf8mb4 < init.sql
-- 注意：密码已使用 bcrypt 哈希存储，明文密码仅用于开发测试

DROP DATABASE IF EXISTS library_db;
CREATE DATABASE library_db DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE library_db;

-- 分类表
CREATE TABLE categories (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(50) NOT NULL,
    description VARCHAR(200) DEFAULT ''
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 用户表（含角色和VIP）
CREATE TABLE users (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(50) NOT NULL,
    student_id VARCHAR(20) NOT NULL UNIQUE,
    phone VARCHAR(20) DEFAULT '',
    password VARCHAR(100) NOT NULL,
    avatar VARCHAR(200) DEFAULT '',
    role ENUM('admin','user') DEFAULT 'user',
    is_vip TINYINT(1) DEFAULT 0 COMMENT '是否VIP用户',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 图书表
CREATE TABLE books (
    id INT PRIMARY KEY AUTO_INCREMENT,
    title VARCHAR(200) NOT NULL,
    author VARCHAR(100) NOT NULL,
    publisher VARCHAR(100) DEFAULT '',
    isbn VARCHAR(20) DEFAULT '',
    category_id INT,
    cover_url VARCHAR(300) DEFAULT '',
    description TEXT,
    total_copies INT DEFAULT 1,
    available_copies INT DEFAULT 1,
    rating DECIMAL(2,1) DEFAULT 0.0,
    is_rare TINYINT(1) DEFAULT 0 COMMENT '是否典藏书籍',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (category_id) REFERENCES categories(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 借阅记录表
CREATE TABLE borrow_records (
    id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    book_id INT NOT NULL,
    borrow_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    due_date DATETIME NOT NULL,
    return_date DATETIME DEFAULT NULL,
    status ENUM('borrowed','returned','overdue') DEFAULT 'borrowed',
    fine DECIMAL(10,2) DEFAULT 0.00 COMMENT '罚金',
    book_type ENUM('normal','rare') DEFAULT 'normal' COMMENT '借阅时书籍类型',
    is_deleted TINYINT(1) DEFAULT 0 COMMENT '是否已删除（回收站）',
    FOREIGN KEY (user_id) REFERENCES users(id),
    FOREIGN KEY (book_id) REFERENCES books(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 收藏表
CREATE TABLE favorites (
    id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    book_id INT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uk_user_book (user_id, book_id),
    FOREIGN KEY (user_id) REFERENCES users(id),
    FOREIGN KEY (book_id) REFERENCES books(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 安全问题表（用于密码找回）
CREATE TABLE security_questions (
    id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    question1 VARCHAR(200) NOT NULL,
    answer1 VARCHAR(200) NOT NULL,
    question2 VARCHAR(200) NOT NULL,
    answer2 VARCHAR(200) NOT NULL,
    question3 VARCHAR(200) NOT NULL,
    answer3 VARCHAR(200) NOT NULL,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uk_user (user_id),
    FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 评论表（支持嵌套回复）
CREATE TABLE reviews (
    id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    book_id INT NOT NULL,
    parent_id INT DEFAULT NULL COMMENT '父评论ID，NULL为顶级评论',
    rating INT DEFAULT NULL CHECK (rating IS NULL OR (rating >= 1 AND rating <= 5)),
    content TEXT NOT NULL,
    is_filtered TINYINT(1) DEFAULT 0 COMMENT '是否被过滤（含敏感词）',
    filter_reason VARCHAR(200) DEFAULT '' COMMENT '过滤原因',
    status ENUM('visible','hidden','deleted') DEFAULT 'visible',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id),
    FOREIGN KEY (book_id) REFERENCES books(id),
    FOREIGN KEY (parent_id) REFERENCES reviews(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 用户封禁记录表
CREATE TABLE user_bans (
    id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    reason VARCHAR(500) NOT NULL,
    ban_days INT NOT NULL COMMENT '封禁天数',
    ban_count INT NOT NULL DEFAULT 1 COMMENT '第几次封禁',
    start_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    end_date DATETIME NOT NULL,
    is_active TINYINT(1) DEFAULT 1 COMMENT '是否有效',
    created_by INT DEFAULT NULL COMMENT '解封操作人',
    FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 敏感词表
CREATE TABLE sensitive_words (
    id INT PRIMARY KEY AUTO_INCREMENT,
    word VARCHAR(50) NOT NULL UNIQUE,
    level INT DEFAULT 1 COMMENT '敏感等级：1=警告，2=过滤，3=严重'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 插入默认敏感词
INSERT INTO sensitive_words (word, level) VALUES
('垃圾', 1), ('傻逼', 2), ('fuck', 2), ('shit', 2),
('狗屁', 1), ('混蛋', 1), ('白痴', 1), ('智障', 2),
('脑残', 2), ('你妈', 3), ('他妈', 2), ('卧槽', 1),
('我靠', 1), ('麻痹', 3), ('草泥马', 3), ('尼玛', 2);

-- ========== 插入数据 ==========

-- 分类
INSERT INTO categories (name, description) VALUES
('计算机科学', '计算机相关技术书籍'),
('文学小说', '中外文学名著及小说'),
('历史传记', '历史事件与人物传记'),
('自然科学', '物理、化学、生物等自然科学'),
('经济管理', '经济学与管理学相关书籍'),
('艺术设计', '美术、设计、音乐等艺术类'),
('哲学思想', '哲学与思想类书籍'),
('外语学习', '英语及其他外语学习资料');

-- 用户（含管理员，张三为VIP用户）
-- 密码已使用 bcrypt 哈希：admin123 / 123456
INSERT INTO users (name, student_id, phone, password, role, is_vip) VALUES
('管理员', 'admin', '13800000000', '$2b$10$vTGx0efsZAZZINNT4p9ileiviPrh3Ns8N/97L3mSFQg33BfOHoEgS', 'admin', 0),
('张三', '2023010101', '13800000001', '$2b$10$RwL3uClo7EdCmAAIodxqpeHg3cPWVkP9Ue9G/obacCttOH.K4BdGu', 'user', 1),
('李四', '2023010102', '13800000002', '$2b$10$RwL3uClo7EdCmAAIodxqpeHg3cPWVkP9Ue9G/obacCttOH.K4BdGu', 'user', 0),
('王五', '2023010103', '13800000003', '$2b$10$RwL3uClo7EdCmAAIodxqpeHg3cPWVkP9Ue9G/obacCttOH.K4BdGu', 'user', 0),
('赵六', '2023010104', '13800000004', '$2b$10$RwL3uClo7EdCmAAIodxqpeHg3cPWVkP9Ue9G/obacCttOH.K4BdGu', 'user', 0);

-- 图书（40+本，覆盖全部8个分类，部分为典藏书籍）
INSERT INTO books (title, author, publisher, isbn, category_id, description, total_copies, available_copies, rating, is_rare) VALUES
-- 计算机科学 (category_id=1)
('深入理解计算机系统', 'Randal E. Bryant', '机械工业出版社', '9787111544937', 1, '程序员必读经典，从程序员视角阐述计算机系统本质。', 3, 3, 4.8, 0),
('算法导论', 'Thomas H. Cormen', '机械工业出版社', '9787111407010', 1, '全面介绍计算机算法的经典教材。', 2, 2, 4.7, 1),
('数据结构与算法分析', 'Mark Allen Weiss', '机械工业出版社', '9787111127482', 1, '数据结构与算法经典教材，注重分析与实现。', 2, 2, 4.4, 0),
('JavaScript高级程序设计', 'Matt Frisbie', '人民邮电出版社', '9787115545381', 1, 'Web前端开发必读经典。', 3, 3, 4.5, 0),
('Python编程：从入门到实践', 'Eric Matthes', '人民邮电出版社', '9787115428028', 1, 'Python入门首选教材，项目驱动学习。', 4, 4, 4.6, 0),
('计算机网络：自顶向下方法', 'James Kurose', '机械工业出版社', '9787111599517', 1, '计算机网络经典教材。', 2, 2, 4.3, 0),

-- 文学小说 (category_id=2)
('红楼梦', '曹雪芹', '人民文学出版社', '9787020002207', 2, '中国古典四大名著之一。', 5, 5, 4.9, 1),
('百年孤独', '加西亚·马尔克斯', '南海出版公司', '9787544253994', 2, '魔幻现实主义文学代表作。', 3, 3, 4.6, 0),
('活着', '余华', '作家出版社', '9787506365437', 2, '讲述一个人一生的苦难与坚韧。', 4, 4, 4.8, 0),
('三体', '刘慈欣', '重庆出版社', '9787536692930', 2, '中国科幻文学里程碑之作。', 5, 5, 4.9, 1),
('小王子', '安托万·德·圣-埃克苏佩里', '人民文学出版社', '9787020042494', 2, '用孩子的眼光审视成人世界的经典童话。', 4, 4, 4.7, 0),
('月亮与六便士', '毛姆', '上海译文出版社', '9787532773824', 2, '以高更为原型探讨理想与现实。', 2, 2, 4.3, 0),
('围城', '钱钟书', '人民文学出版社', '9787020024759', 2, '中国现代文学经典讽刺小说。', 3, 3, 4.5, 0),
('平凡的世界', '路遥', '北京十月文艺出版社', '9787530212004', 2, '全景展现中国当代城乡社会生活。', 4, 4, 4.7, 0),

-- 历史传记 (category_id=3)
('人类简史', '尤瓦尔·赫拉利', '中信出版社', '9787508647357', 3, '全面回顾人类发展历程。', 4, 4, 4.5, 0),
('史蒂夫·乔布斯传', '沃尔特·艾萨克森', '中信出版社', '9787508630069', 3, '苹果公司创始人唯一授权传记。', 3, 3, 4.4, 0),
('万历十五年', '黄仁宇', '中华书局', '9787101054491', 3, '以大历史观审视明朝社会。', 3, 3, 4.6, 1),
('明朝那些事儿', '当年明月', '浙江人民出版社', '9787213036897', 3, '通俗历史读物，讲述明朝三百年。', 5, 5, 4.8, 0),
('枪炮、病菌与钢铁', '贾雷德·戴蒙德', '上海译文出版社', '9787532773497', 3, '人类社会命运的宏大叙事。', 2, 2, 4.3, 0),

-- 自然科学 (category_id=4)
('时间简史', '斯蒂芬·霍金', '湖南科学技术出版社', '9787535732309', 4, '探索时间和空间核心秘密的科普读物。', 2, 2, 4.3, 1),
('自私的基因', '理查德·道金斯', '中信出版社', '9787508660431', 4, '从基因角度解读进化论。', 2, 2, 4.4, 0),
('上帝掷骰子吗', '曹天元', '北京联合出版公司', '9787559628640', 4, '量子物理史话，科普佳作。', 3, 3, 4.6, 0),
('万物简史', '比尔·布莱森', '接力出版社', '9787544832908', 4, '从宇宙大爆炸到人类文明。', 3, 3, 4.5, 0),

-- 经济管理 (category_id=5)
('经济学原理', '曼昆', '北京大学出版社', '9787301150894', 5, '最受欢迎的经济学入门教材。', 3, 3, 4.2, 0),
('管理学', '斯蒂芬·罗宾斯', '中国人民大学出版社', '9787300242101', 5, '全球广泛使用的管理学教材。', 3, 3, 4.1, 0),
('国富论', '亚当·斯密', '商务印书馆', '9787100023887', 5, '现代经济学开山之作。', 2, 2, 4.3, 1),
('思考，快与慢', '丹尼尔·卡尼曼', '中信出版社', '9787508633558', 5, '诺贝尔经济学奖得主经典之作。', 3, 3, 4.4, 0),

-- 艺术设计 (category_id=6)
('设计心理学', '唐纳德·诺曼', '中信出版社', '9787508648330', 6, '设计领域必读经典。', 2, 2, 4.1, 0),
('艺术的故事', '贡布里希', '广西美术出版社', '9787549410422', 6, '艺术史入门经典读物。', 2, 2, 4.5, 1),
('写给大家看的设计书', 'Robin Williams', '人民邮电出版社', '9787115486806', 6, '设计入门必读。', 3, 3, 4.3, 0),

-- 哲学思想 (category_id=7)
('苏菲的世界', '乔斯坦·贾德', '作家出版社', '9787506334624', 7, '以小说形式讲述西方哲学史。', 3, 3, 4.5, 0),
('哲学的故事', '威尔·杜兰特', '三联书店', '9787108009821', 7, '以故事讲述哲学发展历程。', 2, 2, 4.2, 0),
('理想国', '柏拉图', '商务印书馆', '9787100015585', 7, '西方哲学奠基之作。', 2, 2, 4.0, 1),
('沉思录', '马可·奥勒留', '中央编译出版社', '9787511708816', 7, '古罗马皇帝的人生哲学。', 2, 2, 4.3, 0),

-- 外语学习 (category_id=8)
('新概念英语1', 'L.G. Alexander', '外语教学与研究出版社', '9787560013466', 8, '经典英语入门教材。', 5, 5, 4.5, 0),
('新概念英语2', 'L.G. Alexander', '外语教学与研究出版社', '9787560013473', 8, '英语进阶教材。', 5, 5, 4.5, 0),
('英语语法新思维', '张满胜', '群言出版社', '9787800806711', 8, '颠覆传统语法学习方法。', 3, 3, 4.4, 0),
('日语入门', '植村叶子', '外语教学与研究出版社', '9787513594752', 8, '零基础日语入门教材。', 3, 3, 4.2, 0),
('赖世雄美语音标', '赖世雄', '外文出版社', '9787119082165', 8, '美语发音入门经典。', 4, 4, 4.6, 0);

-- 借阅记录
INSERT INTO borrow_records (user_id, book_id, borrow_date, due_date, return_date, status, fine, book_type) VALUES
(2, 7, '2026-05-01', '2026-05-15', '2026-05-14', 'returned', 0.00, 'normal'),
(2, 10, '2026-06-10', '2026-06-15', NULL, 'borrowed', 0.00, 'rare'),
(2, 1, '2026-06-05', '2026-06-19', NULL, 'borrowed', 0.00, 'normal'),
(3, 15, '2026-05-20', '2026-06-03', '2026-06-01', 'returned', 0.00, 'normal'),
(3, 9, '2026-06-12', '2026-06-26', NULL, 'borrowed', 0.00, 'normal'),
(4, 20, '2026-06-01', '2026-06-15', NULL, 'overdue', 0.00, 'normal'),
(4, 11, '2026-06-08', '2026-06-22', NULL, 'borrowed', 0.00, 'normal'),
(2, 31, '2026-06-12', '2026-06-26', NULL, 'borrowed', 0.00, 'normal'),
(3, 21, '2026-06-13', '2026-06-27', NULL, 'borrowed', 0.00, 'normal');

-- 收藏记录
INSERT INTO favorites (user_id, book_id) VALUES
(2, 10), (2, 9), (2, 1), (2, 21),
(3, 15), (3, 7), (3, 31),
(4, 11), (4, 33);
