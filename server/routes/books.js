const express = require('express');
const router = express.Router();
const pool = require('../config/db');
const { query, param, validationResult } = require('express-validator');

// 输入校验中间件
function validate(req, res, next) {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    return res.status(400).json({ code: 400, message: errors.array()[0].msg });
  }
  next();
}

// 获取图书列表（支持分页、多维度搜索）
router.get('/', [
  query('page').optional().isInt({ min: 1 }).withMessage('页码必须为正整数'),
  query('pageSize').optional().isInt({ min: 1, max: 100 }).withMessage('每页数量必须在1-100之间'),
  validate
], async (req, res) => {
  try {
    const { page = 1, pageSize = 20, category_id, keyword, publisher, author, is_rare, book_type } = req.query;
    const pageNum = Math.max(1, Number(page) || 1);
    const pageSizeNum = Math.min(100, Math.max(1, Number(pageSize) || 20));
    const offset = (pageNum - 1) * pageSizeNum;

    let sql = 'SELECT b.*, c.name as category_name FROM books b LEFT JOIN categories c ON b.category_id = c.id WHERE 1=1';
    let countSql = 'SELECT COUNT(*) as total FROM books b WHERE 1=1';
    const params = [];
    const countParams = [];

    // 分类筛选
    if (category_id) {
      sql += ' AND b.category_id = ?';
      countSql += ' AND b.category_id = ?';
      params.push(Number(category_id));
      countParams.push(Number(category_id));
    }

    // 关键词模糊搜索（书名、作者、ISBN、出版社、简介）
    if (keyword) {
      sql += ' AND (b.title LIKE ? OR b.author LIKE ? OR b.isbn LIKE ? OR b.publisher LIKE ? OR b.description LIKE ?)';
      countSql += ' AND (b.title LIKE ? OR b.author LIKE ? OR b.isbn LIKE ? OR b.publisher LIKE ? OR b.description LIKE ?)';
      const kw = `%${keyword}%`;
      params.push(kw, kw, kw, kw, kw);
      countParams.push(kw, kw, kw, kw, kw);
    }

    // 出版社精确筛选
    if (publisher) {
      sql += ' AND b.publisher LIKE ?';
      countSql += ' AND b.publisher LIKE ?';
      params.push(`%${publisher}%`);
      countParams.push(`%${publisher}%`);
    }

    // 作者精确筛选
    if (author) {
      sql += ' AND b.author LIKE ?';
      countSql += ' AND b.author LIKE ?';
      params.push(`%${author}%`);
      countParams.push(`%${author}%`);
    }

    // 典藏/普通筛选
    if (is_rare !== undefined && is_rare !== '') {
      sql += ' AND b.is_rare = ?';
      countSql += ' AND b.is_rare = ?';
      params.push(Number(is_rare));
      countParams.push(Number(is_rare));
    }

    // book_type: rare 或 normal
    if (book_type === 'rare') {
      sql += ' AND b.is_rare = 1';
      countSql += ' AND b.is_rare = 1';
    } else if (book_type === 'normal') {
      sql += ' AND b.is_rare = 0';
      countSql += ' AND b.is_rare = 0';
    }

    sql += ' ORDER BY b.id DESC LIMIT ? OFFSET ?';
    params.push(pageSizeNum, offset);

    const [books] = await pool.query(sql, params);
    const [countResult] = await pool.query(countSql, countParams);

    res.json({
      code: 200,
      data: {
        list: books,
        total: countResult[0].total,
        page: pageNum,
        pageSize: pageSizeNum
      }
    });
  } catch (err) {
    console.error('获取图书列表失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取所有分类
router.get('/categories', async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT * FROM categories ORDER BY id');
    res.json({ code: 200, data: rows });
  } catch (err) {
    console.error('获取分类失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取图书详情
router.get('/:id', [
  param('id').isInt().withMessage('无效的图书ID'),
  validate
], async (req, res) => {
  try {
    const [rows] = await pool.query(
      'SELECT b.*, c.name as category_name FROM books b LEFT JOIN categories c ON b.category_id = c.id WHERE b.id = ?',
      [req.params.id]
    );
    if (rows.length === 0) {
      return res.status(404).json({ code: 404, message: '图书不存在' });
    }
    res.json({ code: 200, data: rows[0] });
  } catch (err) {
    console.error('获取图书详情失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

module.exports = router;
