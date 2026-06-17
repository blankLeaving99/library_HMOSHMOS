const express = require('express');
const router = express.Router();
const pool = require('../config/db');
const { body, param, validationResult } = require('express-validator');
const { authenticate } = require('../middleware/auth');

// 所有收藏路由都需要登录
router.use(authenticate);

// 输入校验中间件
function validate(req, res, next) {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    return res.status(400).json({ code: 400, message: errors.array()[0].msg });
  }
  next();
}

// 获取用户收藏列表（只能查看自己的）
router.get('/user/:userId', [
  param('userId').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    // 防 IDOR
    if (req.user.role !== 'admin' && req.user.id !== Number(req.params.userId)) {
      return res.status(403).json({ code: 403, message: '无权查看其他用户的收藏' });
    }

    const [rows] = await pool.query(
      `SELECT f.id as favorite_id, f.created_at as favorite_date, b.*, c.name as category_name
       FROM favorites f
       JOIN books b ON f.book_id = b.id
       LEFT JOIN categories c ON b.category_id = c.id
       WHERE f.user_id = ?
       ORDER BY f.created_at DESC`,
      [req.params.userId]
    );
    res.json({ code: 200, data: rows });
  } catch (err) {
    console.error('获取收藏失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 添加收藏
router.post('/', [
  body('book_id').isInt({ min: 1 }).withMessage('无效的图书ID'),
  validate
], async (req, res) => {
  try {
    const book_id = req.body.book_id;
    const user_id = req.user.id; // 从 JWT 获取，防 IDOR

    await pool.query(
      'INSERT IGNORE INTO favorites (user_id, book_id) VALUES (?, ?)',
      [user_id, book_id]
    );
    res.json({ code: 200, message: '收藏成功' });
  } catch (err) {
    console.error('收藏失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 取消收藏
router.delete('/', [
  body('book_id').isInt({ min: 1 }).withMessage('无效的图书ID'),
  validate
], async (req, res) => {
  try {
    const book_id = req.body.book_id;
    const user_id = req.user.id; // 从 JWT 获取，防 IDOR

    await pool.query(
      'DELETE FROM favorites WHERE user_id = ? AND book_id = ?',
      [user_id, book_id]
    );
    res.json({ code: 200, message: '取消收藏' });
  } catch (err) {
    console.error('取消收藏失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 检查是否已收藏（只能检查自己的）
router.get('/check/:userId/:bookId', [
  param('userId').isInt().withMessage('无效的用户ID'),
  param('bookId').isInt().withMessage('无效的图书ID'),
  validate
], async (req, res) => {
  try {
    // 防 IDOR
    if (req.user.role !== 'admin' && req.user.id !== Number(req.params.userId)) {
      return res.status(403).json({ code: 403, message: '无权检查其他用户的收藏状态' });
    }

    const [rows] = await pool.query(
      'SELECT id FROM favorites WHERE user_id = ? AND book_id = ?',
      [req.params.userId, req.params.bookId]
    );
    res.json({ code: 200, data: { isFavorite: rows.length > 0 } });
  } catch (err) {
    console.error('检查收藏失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

module.exports = router;
