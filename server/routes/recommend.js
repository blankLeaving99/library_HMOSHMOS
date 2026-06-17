const express = require('express');
const router = express.Router();
const pool = require('../config/db');
const { param, validationResult } = require('express-validator');
const { authenticate } = require('../middleware/auth');

// 推荐路由需要登录
router.use(authenticate);

// 输入校验中间件
function validate(req, res, next) {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    return res.status(400).json({ code: 400, message: errors.array()[0].msg });
  }
  next();
}

// 图书推荐（基于用户借阅历史 + 收藏的分类推荐）
router.get('/:userId', [
  param('userId').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    const userId = req.params.userId;

    // 防 IDOR：只能查看自己的推荐
    if (req.user.role !== 'admin' && req.user.id !== Number(userId)) {
      return res.status(403).json({ code: 403, message: '无权查看其他用户的推荐' });
    }

    // 获取用户借过的图书分类
    const [borrowedCategories] = await pool.query(
      `SELECT DISTINCT b.category_id, COUNT(*) as cnt
       FROM borrow_records br
       JOIN books b ON br.book_id = b.id
       WHERE br.user_id = ? AND br.is_deleted = 0 AND b.category_id IS NOT NULL
       GROUP BY b.category_id
       ORDER BY cnt DESC`,
      [userId]
    );

    // 获取用户收藏的图书分类
    const [favCategories] = await pool.query(
      `SELECT DISTINCT b.category_id, COUNT(*) as cnt
       FROM favorites f
       JOIN books b ON f.book_id = b.id
       WHERE f.user_id = ? AND b.category_id IS NOT NULL
       GROUP BY b.category_id
       ORDER BY cnt DESC`,
      [userId]
    );

    // 合并分类偏好（借阅权重 + 收藏权重）
    const categoryMap = new Map();
    for (const r of borrowedCategories) {
      categoryMap.set(r.category_id, (categoryMap.get(r.category_id) || 0) + r.cnt * 2);
    }
    for (const r of favCategories) {
      categoryMap.set(r.category_id, (categoryMap.get(r.category_id) || 0) + r.cnt * 3);
    }

    // 按权重排序分类
    const sortedCategories = [...categoryMap.entries()]
      .sort((a, b) => b[1] - a[1])
      .map(e => e[0]);

    // 获取用户已借和已收藏的图书ID
    const [borrowedBooks] = await pool.query(
      'SELECT book_id FROM borrow_records WHERE user_id = ? AND is_deleted = 0', [userId]
    );
    const [favBooks] = await pool.query(
      'SELECT book_id FROM favorites WHERE user_id = ?', [userId]
    );
    const excludeIds = new Set([
      ...borrowedBooks.map(r => r.book_id),
      ...favBooks.map(r => r.book_id)
    ]);

    let recommended = [];

    if (sortedCategories.length > 0) {
      // 基于偏好分类推荐
      let sql = `SELECT b.*, c.name as category_name
                 FROM books b
                 LEFT JOIN categories c ON b.category_id = c.id
                 WHERE b.available_copies > 0`;
      const params = [];

      if (excludeIds.size > 0) {
        sql += ` AND b.id NOT IN (?)`;
        params.push([...excludeIds]);
      }

      // 优先推荐偏好分类，按评分排序
      const placeholders = sortedCategories.map(() => '?').join(',');
      sql += ` ORDER BY CASE WHEN b.category_id IN (${placeholders}) THEN 0 ELSE 1 END, b.rating DESC LIMIT 10`;
      params.push(...sortedCategories);

      const [rows] = await pool.query(sql, params);
      recommended = rows;
    }

    // 如果推荐不够，补充高评分图书
    if (recommended.length < 10) {
      const existIds = recommended.map(b => b.id);
      let supplementSql = `SELECT b.*, c.name as category_name
                           FROM books b
                           LEFT JOIN categories c ON b.category_id = c.id
                           WHERE b.available_copies > 0`;
      const supplementParams = [];

      const allExclude = [...existIds, ...excludeIds];
      if (allExclude.length > 0) {
        supplementSql += ' AND b.id NOT IN (?)';
        supplementParams.push(allExclude);
      }

      supplementSql += ' ORDER BY b.rating DESC LIMIT ?';
      supplementParams.push(10 - recommended.length);

      const [supplement] = await pool.query(supplementSql, supplementParams);
      recommended = [...recommended, ...supplement];
    }

    res.json({ code: 200, data: recommended });
  } catch (err) {
    console.error('获取推荐失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

module.exports = router;
