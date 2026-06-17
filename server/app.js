require('dotenv').config();

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');

const booksRouter = require('./routes/books');
const borrowsRouter = require('./routes/borrows');
const usersRouter = require('./routes/users');
const recommendRouter = require('./routes/recommend');
const adminRouter = require('./routes/admin');
const favoritesRouter = require('./routes/favorites');
const reviewsRouter = require('./routes/reviews');

const app = express();
const PORT = process.env.PORT || 3000;

// 安全 HTTP 头
app.use(helmet());

// CORS — 仅允许指定来源（生产环境请改为前端实际域名）
app.use(cors({
  origin: process.env.CORS_ORIGIN || '*',
  methods: ['GET', 'POST', 'PUT', 'DELETE'],
  allowedHeaders: ['Content-Type', 'Authorization']
}));

// 请求体解析
app.use(express.json({ limit: '1mb' }));

// 全局速率限制
const globalLimiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 分钟
  max: 200,                  // 每个 IP 最多 200 次请求
  standardHeaders: true,
  legacyHeaders: false,
  message: { code: 429, message: '请求过于频繁，请稍后再试' }
});
app.use(globalLimiter);

// 登录/注册专用速率限制（更严格）
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  message: { code: 429, message: '登录尝试过多，请15分钟后再试' }
});
app.use('/api/users/login', authLimiter);
app.use('/api/users/register', authLimiter);
app.use('/api/users/reset-password', authLimiter);

// 路由
app.use('/api/books', booksRouter);
app.use('/api/borrows', borrowsRouter);
app.use('/api/users', usersRouter);
app.use('/api/recommend', recommendRouter);
app.use('/api/admin', adminRouter);
app.use('/api/favorites', favoritesRouter);
app.use('/api/reviews', reviewsRouter);

// 健康检查
app.get('/api/health', (req, res) => {
  res.json({ status: 'ok', message: '图书馆服务运行中' });
});

// 全局错误处理
app.use((err, req, res, next) => {
  console.error('未捕获的错误:', err);
  res.status(500).json({ code: 500, message: '服务器内部错误' });
});

// 启动服务
app.listen(PORT, '0.0.0.0', () => {
  console.log(`图书馆后端服务已启动: http://localhost:${PORT}`);
});
