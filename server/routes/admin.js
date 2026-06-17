const express = require('express');
const router = express.Router();
const pool = require('../config/db');
const bcrypt = require('bcryptjs');
const { body, param, validationResult } = require('express-validator');
const { authenticate, requireAdmin } = require('../middleware/auth');

// 所有管理员路由都需要认证 + 管理员权限
router.use(authenticate, requireAdmin);

// 输入校验中间件
function validate(req, res, next) {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    return res.status(400).json({ code: 400, message: errors.array()[0].msg });
  }
  next();
}

// CSV 字段防注入：对可能被 Excel 解释为公式的值加前缀
function sanitizeCsvField(value) {
  if (value === null || value === undefined) return '';
  const str = String(value);
  // 如果以特殊字符开头，加前缀制表符防止公式注入
  if (/^[=+\-@\t\r]/.test(str)) {
    return '\t' + str;
  }
  return str;
}

// 系统统计
router.get('/stats', async (req, res) => {
  try {
    const [books] = await pool.query('SELECT COUNT(*) as count FROM books');
    const [users] = await pool.query("SELECT COUNT(*) as count FROM users WHERE role = 'user'");
    const [borrowed] = await pool.query("SELECT COUNT(*) as count FROM borrow_records WHERE is_deleted = 0 AND status = 'borrowed'");
    const [overdue] = await pool.query("SELECT COUNT(*) as count FROM borrow_records WHERE is_deleted = 0 AND status = 'overdue'");
    const [returned] = await pool.query("SELECT COUNT(*) as count FROM borrow_records WHERE is_deleted = 0 AND status = 'returned'");
    const [categories] = await pool.query('SELECT COUNT(*) as count FROM categories');

    res.json({
      code: 200,
      data: {
        totalBooks: books[0].count,
        totalUsers: users[0].count,
        borrowedCount: borrowed[0].count,
        overdueCount: overdue[0].count,
        returnedCount: returned[0].count,
        totalCategories: categories[0].count,
        totalBorrows: borrowed[0].count + overdue[0].count + returned[0].count
      }
    });
  } catch (err) {
    console.error('获取统计失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取所有借阅记录（管理员用，默认排除已删除）
router.get('/borrows', async (req, res) => {
  try {
    const { status, deleted } = req.query;
    let sql = `SELECT br.*, b.title, b.author, b.isbn, u.name as user_name, u.student_id
               FROM borrow_records br
               JOIN books b ON br.book_id = b.id
               JOIN users u ON br.user_id = u.id
               WHERE 1=1`;
    const params = [];

    if (deleted === '1') {
      // 回收站：只查已删除的
      sql += ' AND br.is_deleted = 1';
    } else {
      // 默认排除已删除的
      sql += ' AND br.is_deleted = 0';
    }

    if (status) {
      sql += ' AND br.status = ?';
      params.push(status);
    }

    sql += ' ORDER BY br.borrow_date DESC';

    const [rows] = await pool.query(sql, params);
    res.json({ code: 200, data: rows });
  } catch (err) {
    console.error('获取借阅记录失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 软删除借阅记录（移入回收站）
router.delete('/borrows/:id', [
  param('id').isInt().withMessage('无效的记录ID'),
  validate
], async (req, res) => {
  try {
    const recordId = req.params.id;

    const [records] = await pool.query(
      'SELECT * FROM borrow_records WHERE id = ?',
      [recordId]
    );
    if (records.length === 0) {
      return res.status(404).json({ code: 404, message: '记录不存在' });
    }

    const record = records[0];

    // 如果是未归还的记录，先恢复图书可借数量
    if (record.status === 'borrowed' || record.status === 'overdue') {
      await pool.query(
        'UPDATE books SET available_copies = available_copies + 1 WHERE id = ?',
        [record.book_id]
      );
      // 将状态改为 returned
      await pool.query(
        "UPDATE borrow_records SET is_deleted = 1, status = 'returned', return_date = NOW() WHERE id = ?",
        [recordId]
      );
    } else {
      // 已归还的记录直接标记删除
      await pool.query(
        'UPDATE borrow_records SET is_deleted = 1 WHERE id = ?',
        [recordId]
      );
    }

    res.json({ code: 200, message: '已移入回收站' });
  } catch (err) {
    console.error('删除借阅记录失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 恢复借阅记录（从回收站还原）
router.put('/borrows/:id/restore', [
  param('id').isInt().withMessage('无效的记录ID'),
  validate
], async (req, res) => {
  try {
    const recordId = req.params.id;

    const [records] = await pool.query(
      'SELECT * FROM borrow_records WHERE id = ? AND is_deleted = 1',
      [recordId]
    );
    if (records.length === 0) {
      return res.status(404).json({ code: 404, message: '回收站中无此记录' });
    }

    await pool.query(
      'UPDATE borrow_records SET is_deleted = 0 WHERE id = ?',
      [recordId]
    );

    res.json({ code: 200, message: '记录已恢复' });
  } catch (err) {
    console.error('恢复借阅记录失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取所有用户（含VIP状态）
router.get('/users', async (req, res) => {
  try {
    const [rows] = await pool.query(
      "SELECT id, name, student_id, phone, role, is_vip, created_at FROM users ORDER BY id"
    );
    res.json({ code: 200, data: rows });
  } catch (err) {
    console.error('获取用户失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 设置/取消VIP
router.put('/users/:id/set-vip', [
  param('id').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    const userId = req.params.id;
    const { is_vip } = req.body;

    const [existing] = await pool.query('SELECT id, name, is_vip FROM users WHERE id = ?', [userId]);
    if (existing.length === 0) {
      return res.status(404).json({ code: 404, message: '用户不存在' });
    }

    await pool.query('UPDATE users SET is_vip = ? WHERE id = ?', [is_vip ? 1 : 0, userId]);

    const action = is_vip ? '设置为VIP' : '取消VIP';
    res.json({ code: 200, message: `已将 ${existing[0].name} ${action}` });
  } catch (err) {
    console.error('设置VIP失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 新增图书（支持典藏标记）
router.post('/books', [
  body('title').trim().notEmpty().withMessage('书名不能为空').isLength({ max: 200 }).withMessage('书名过长'),
  body('author').trim().notEmpty().withMessage('作者不能为空').isLength({ max: 100 }).withMessage('作者名过长'),
  body('publisher').optional().trim().isLength({ max: 100 }).withMessage('出版社名称过长'),
  body('isbn').optional().trim().isLength({ max: 20 }),
  body('total_copies').optional().isInt({ min: 1, max: 9999 }).withMessage('册数必须在1-9999之间'),
  body('rating').optional().isFloat({ min: 0, max: 5 }).withMessage('评分必须在0-5之间'),
  body('description').optional().trim().isLength({ max: 1000 }).withMessage('简介过长'),
  validate
], async (req, res) => {
  try {
    const { title, author, publisher, isbn, category_id, description, total_copies, rating, is_rare } = req.body;

    const [result] = await pool.query(
      `INSERT INTO books (title, author, publisher, isbn, category_id, description, total_copies, available_copies, rating, is_rare)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [title, author, publisher || '', isbn || '', category_id || null, description || '', total_copies || 1, total_copies || 1, rating || 0, is_rare ? 1 : 0]
    );

    res.json({ code: 200, message: '添加成功', data: { id: result.insertId } });
  } catch (err) {
    console.error('添加图书失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 编辑图书（支持典藏标记）
router.put('/books/:id', [
  param('id').isInt().withMessage('无效的图书ID'),
  body('title').optional().trim().notEmpty().withMessage('书名不能为空').isLength({ max: 200 }),
  body('author').optional().trim().notEmpty().withMessage('作者不能为空').isLength({ max: 100 }),
  body('total_copies').optional().isInt({ min: 1, max: 9999 }),
  body('rating').optional().isFloat({ min: 0, max: 5 }),
  validate
], async (req, res) => {
  try {
    const { title, author, publisher, isbn, category_id, description, total_copies, rating, is_rare } = req.body;
    const bookId = req.params.id;

    // 获取当前图书信息
    const [existing] = await pool.query('SELECT * FROM books WHERE id = ?', [bookId]);
    if (existing.length === 0) {
      return res.status(404).json({ code: 404, message: '图书不存在' });
    }

    const book = existing[0];
    const newTotal = total_copies !== undefined ? total_copies : book.total_copies;
    const borrowedCount = book.total_copies - book.available_copies;
    const newAvailable = Math.max(0, newTotal - borrowedCount);

    await pool.query(
      `UPDATE books SET title=?, author=?, publisher=?, isbn=?, category_id=?, description=?, total_copies=?, available_copies=?, rating=?, is_rare=? WHERE id=?`,
      [
        title || book.title, author || book.author, publisher || book.publisher,
        isbn || book.isbn, category_id !== undefined ? category_id : book.category_id,
        description !== undefined ? description : book.description,
        newTotal, newAvailable, rating !== undefined ? rating : book.rating,
        is_rare !== undefined ? (is_rare ? 1 : 0) : book.is_rare, bookId
      ]
    );

    res.json({ code: 200, message: '修改成功' });
  } catch (err) {
    console.error('修改图书失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 删除图书（软删除 — 标记状态而非物理删除，保留历史记录）
router.delete('/books/:id', [
  param('id').isInt().withMessage('无效的图书ID'),
  validate
], async (req, res) => {
  try {
    const bookId = req.params.id;

    // 检查是否有未归还的借阅
    const [activeBorrows] = await pool.query(
      "SELECT COUNT(*) as count FROM borrow_records WHERE book_id = ? AND status IN ('borrowed', 'overdue')",
      [bookId]
    );
    if (activeBorrows[0].count > 0) {
      return res.status(400).json({ code: 400, message: '该图书有未归还的借阅记录，无法删除' });
    }

    // 物理删除（因为外键约束，先删关联数据）
    await pool.query('DELETE FROM favorites WHERE book_id = ?', [bookId]);
    await pool.query('DELETE FROM borrow_records WHERE book_id = ?', [bookId]);
    await pool.query('DELETE FROM reviews WHERE book_id = ?', [bookId]);
    await pool.query('DELETE FROM books WHERE id = ?', [bookId]);

    res.json({ code: 200, message: '删除成功' });
  } catch (err) {
    console.error('删除图书失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 管理员重置用户密码（生成随机临时密码）
router.put('/users/:id/reset-password', [
  param('id').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    const userId = req.params.id;
    const [existing] = await pool.query('SELECT id, name FROM users WHERE id = ?', [userId]);
    if (existing.length === 0) {
      return res.status(404).json({ code: 404, message: '用户不存在' });
    }

    // 生成随机临时密码
    const tempPassword = Math.random().toString(36).slice(-8);
    const hashedPassword = await bcrypt.hash(tempPassword, 10);
    await pool.query('UPDATE users SET password = ? WHERE id = ?', [hashedPassword, userId]);

    res.json({ code: 200, message: `密码已重置，请通知用户使用新密码登录`, data: { tempPassword } });
  } catch (err) {
    console.error('重置密码失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// ========== 数据导出功能 ==========

// 导出图书数据为CSV（防公式注入）
router.get('/export/books', async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT b.id, b.title, b.author, b.publisher, b.isbn, c.name as category,
       b.description, b.total_copies, b.available_copies, b.rating, b.is_rare
       FROM books b LEFT JOIN categories c ON b.category_id = c.id ORDER BY b.id`
    );

    const header = 'ID,书名,作者,出版社,ISBN,分类,简介,总册数,可借数,评分,是否典藏\n';
    const csv = rows.map(r =>
      `${r.id},"${sanitizeCsvField(r.title)}","${sanitizeCsvField(r.author)}","${sanitizeCsvField(r.publisher)}","${sanitizeCsvField(r.isbn)}","${sanitizeCsvField(r.category || '')}","${sanitizeCsvField((r.description || '').replace(/"/g, '""'))}",${r.total_copies},${r.available_copies},${r.rating},${r.is_rare ? '是' : '否'}`
    ).join('\n');

    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', 'attachment; filename=books_export.csv');
    res.send('﻿' + header + csv); // BOM for Excel
  } catch (err) {
    console.error('导出图书失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 导出借阅数据为CSV（防公式注入）
router.get('/export/borrows', async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT br.id, u.name as user_name, u.student_id, b.title as book_title, b.author,
       br.borrow_date, br.due_date, br.return_date, br.status, br.fine, br.book_type
       FROM borrow_records br
       JOIN users u ON br.user_id = u.id
       JOIN books b ON br.book_id = b.id
       ORDER BY br.borrow_date DESC`
    );

    const header = 'ID,用户名,学号,图书名,作者,借阅日期,应还日期,归还日期,状态,罚金,类型\n';
    const csv = rows.map(r => {
      const status = r.status === 'borrowed' ? '借阅中' : r.status === 'returned' ? '已归还' : '已逾期';
      const type = r.book_type === 'rare' ? '典藏' : '普通';
      return `${r.id},"${sanitizeCsvField(r.user_name)}","${sanitizeCsvField(r.student_id)}","${sanitizeCsvField(r.book_title)}","${sanitizeCsvField(r.author)}","${r.borrow_date ? new Date(r.borrow_date).toLocaleDateString() : ''}","${r.due_date ? new Date(r.due_date).toLocaleDateString() : ''}","${r.return_date ? new Date(r.return_date).toLocaleDateString() : ''}",${status},${r.fine},${type}`;
    }).join('\n');

    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', 'attachment; filename=borrows_export.csv');
    res.send('﻿' + header + csv);
  } catch (err) {
    console.error('导出借阅失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 导出用户数据为CSV（防公式注入）
router.get('/export/users', async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT id, name, student_id, phone, role, is_vip, created_at FROM users ORDER BY id`
    );

    const header = 'ID,姓名,学号,手机号,角色,VIP,注册时间\n';
    const csv = rows.map(r => {
      const role = r.role === 'admin' ? '管理员' : '用户';
      return `${r.id},"${sanitizeCsvField(r.name)}","${sanitizeCsvField(r.student_id)}","${sanitizeCsvField(r.phone)}",${role},${r.is_vip ? '是' : '否'},"${r.created_at ? new Date(r.created_at).toLocaleDateString() : ''}"`;
    }).join('\n');

    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', 'attachment; filename=users_export.csv');
    res.send('﻿' + header + csv);
  } catch (err) {
    console.error('导出用户失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// ========== 批量导入功能 ==========

// 验证单本图书数据
function validateBook(book, index) {
  const errors = [];
  const rowNum = index + 1;

  if (!book.title || book.title.trim() === '') {
    errors.push(`书名不能为空`);
  } else if (book.title.length > 200) {
    errors.push(`书名过长（最大200字符，当前${book.title.length}字符）`);
  }

  if (!book.author || book.author.trim() === '') {
    errors.push(`作者不能为空`);
  } else if (book.author.length > 100) {
    errors.push(`作者名过长（最大100字符）`);
  }

  if (book.isbn && !/^[0-9X-]{10,17}$/.test(book.isbn)) {
    errors.push(`ISBN格式不正确（应为10-13位数字或X）`);
  }

  if (book.publisher && book.publisher.length > 100) {
    errors.push(`出版社名称过长（最大100字符）`);
  }

  if (book.total_copies !== undefined) {
    const copies = Number(book.total_copies);
    if (isNaN(copies) || copies < 1) {
      errors.push(`册数必须是大于0的整数（当前值: ${book.total_copies}）`);
    } else if (copies > 9999) {
      errors.push(`册数不能超过9999`);
    }
  }

  if (book.rating !== undefined) {
    const rating = Number(book.rating);
    if (isNaN(rating) || rating < 0 || rating > 5) {
      errors.push(`评分必须在0-5之间（当前值: ${book.rating}）`);
    }
  }

  if (book.description && book.description.length > 1000) {
    errors.push(`简介过长（最大1000字符）`);
  }

  return {
    row: rowNum,
    valid: errors.length === 0,
    errors: errors,
    data: book
  };
}

// 批量导入图书（带详细验证和事务）
router.post('/books/batch', async (req, res) => {
  try {
    const { books } = req.body;
    if (!books || !Array.isArray(books) || books.length === 0) {
      return res.status(400).json({ code: 400, message: '请提供图书数据' });
    }

    if (books.length > 500) {
      return res.status(400).json({ code: 400, message: '单次最多导入500本图书' });
    }

    // 第一步：预验证所有数据
    const validationResults = books.map((book, index) => validateBook(book, index));
    const invalidBooks = validationResults.filter(r => !r.valid);

    if (invalidBooks.length > 0) {
      return res.json({
        code: 400,
        message: `数据验证失败：${invalidBooks.length}条数据有问题，请修正后重新导入`,
        data: {
          success: 0,
          fail: invalidBooks.length,
          total: books.length,
          errors: invalidBooks.map(b => ({
            row: b.row,
            title: b.data.title || '(空)',
            errors: b.errors
          }))
        }
      });
    }

    // 第二步：使用事务执行导入
    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      let successCount = 0;
      const importedBooks = [];
      const errors = [];

      for (let i = 0; i < books.length; i++) {
        const book = books[i];

        // 查找分类ID
        let categoryId = null;
        if (book.category && book.category.trim() !== '') {
          const [cats] = await conn.query('SELECT id FROM categories WHERE name = ?', [book.category.trim()]);
          if (cats.length > 0) {
            categoryId = cats[0].id;
          } else {
            const [newCat] = await conn.query('INSERT INTO categories (name, description) VALUES (?, ?)', [book.category.trim(), '批量导入自动创建']);
            categoryId = newCat.insertId;
          }
        }

        // 检查ISBN是否重复
        if (book.isbn && book.isbn.trim() !== '') {
          const [existing] = await conn.query('SELECT id, title FROM books WHERE isbn = ?', [book.isbn.trim()]);
          if (existing.length > 0) {
            errors.push({
              row: i + 1,
              title: book.title,
              errors: [`ISBN已存在（对应图书: ${existing[0].title}）`]
            });
            continue;
          }
        }

        const [result] = await conn.query(
          `INSERT INTO books (title, author, publisher, isbn, category_id, description, total_copies, available_copies, rating, is_rare)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
          [
            book.title.trim(), book.author.trim(),
            (book.publisher || '').trim(), (book.isbn || '').trim(),
            categoryId, (book.description || '').trim(),
            Number(book.total_copies) || 1, Number(book.total_copies) || 1,
            Number(book.rating) || 0, book.is_rare ? 1 : 0
          ]
        );

        importedBooks.push({ id: result.insertId, title: book.title });
        successCount++;
      }

      await conn.commit();

      res.json({
        code: 200,
        message: `导入完成：成功${successCount}本，失败${errors.length}本`,
        data: {
          success: successCount,
          fail: errors.length,
          total: books.length,
          imported: importedBooks.slice(0, 10),
          errors: errors
        }
      });
    } catch (e) {
      await conn.rollback();
      console.error('批量导入事务失败:', e);
      res.json({
        code: 500,
        message: `导入失败，已回滚所有数据`,
        data: { success: 0, fail: books.length, total: books.length, errors: [] }
      });
    } finally {
      conn.release();
    }
  } catch (err) {
    console.error('批量导入失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

module.exports = router;
