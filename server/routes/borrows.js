const express = require('express');
const router = express.Router();
const pool = require('../config/db');
const { body, param, query, validationResult } = require('express-validator');
const { authenticate } = require('../middleware/auth');

// 所有借阅路由都需要登录
router.use(authenticate);

// 输入校验中间件
function validate(req, res, next) {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    return res.status(400).json({ code: 400, message: errors.array()[0].msg });
  }
  next();
}

// 罚金规则
const FINE_NORMAL = 0.5;  // 普通书籍 0.5元/天
const FINE_RARE = 1.0;    // 典藏书籍 1元/天

// 借阅规则
const MAX_BORROW_NORMAL = 5;   // 普通用户最多借5本
const MAX_BORROW_VIP = 10;     // VIP用户最多借10本
const MAX_BORROW_RARE_VIP = 1; // VIP最多借1本典藏
const DUE_DAYS_NORMAL = 14;    // 普通书籍最大借期14天
const DUE_DAYS_RARE = 5;       // 典藏书籍最大借期5天

// 借阅图书（含同步互斥 + 规则校验）
router.post('/', [
  body('book_id').isInt({ min: 1 }).withMessage('无效的图书ID'),
  validate
], async (req, res) => {
  const conn = await pool.getConnection();
  try {
    const book_id = req.body.book_id;
    const user_id = req.user.id; // 从 JWT 获取，防 IDOR

    await conn.beginTransaction();

    // 1. 使用 FOR UPDATE 加行锁，解决同一本书并发借阅的互斥问题
    const [books] = await conn.query(
      'SELECT * FROM books WHERE id = ? FOR UPDATE',
      [book_id]
    );
    if (books.length === 0) {
      await conn.rollback();
      conn.release();
      return res.status(404).json({ code: 404, message: '图书不存在' });
    }

    const book = books[0];
    if (book.available_copies <= 0) {
      await conn.rollback();
      conn.release();
      return res.status(400).json({ code: 400, message: '该图书暂无可借副本' });
    }

    // 2. 获取用户信息（VIP状态）
    const [users] = await conn.query('SELECT * FROM users WHERE id = ?', [user_id]);
    if (users.length === 0) {
      await conn.rollback();
      conn.release();
      return res.status(404).json({ code: 404, message: '用户不存在' });
    }
    const user = users[0];
    const isVip = user.is_vip === 1;
    const isAdmin = user.role === 'admin';
    const maxBorrow = isAdmin ? 999 : (isVip ? MAX_BORROW_VIP : MAX_BORROW_NORMAL);

    // 3. 检查用户当前借阅数量
    const [activeBorrows] = await conn.query(
      "SELECT COUNT(*) as count FROM borrow_records WHERE user_id = ? AND is_deleted = 0 AND status IN ('borrowed', 'overdue')",
      [user_id]
    );
    if (activeBorrows[0].count >= maxBorrow) {
      await conn.rollback();
      conn.release();
      return res.status(400).json({
        code: 400,
        message: `借阅数量已达上限（${isVip ? 'VIP' : '普通'}用户最多${maxBorrow}本）`
      });
    }

    // 4. 检查是否已借过此书且未归还
    const [existing] = await conn.query(
      "SELECT id FROM borrow_records WHERE user_id = ? AND book_id = ? AND is_deleted = 0 AND status IN ('borrowed', 'overdue')",
      [user_id, book_id]
    );
    if (existing.length > 0) {
      await conn.rollback();
      conn.release();
      return res.status(400).json({ code: 400, message: '您已借过此书，请先归还' });
    }

    // 5. 典藏书籍规则（管理员可直接借阅，不受限制）
    const isRare = book.is_rare === 1;
    if (isRare && !isAdmin) {
      if (!isVip) {
        await conn.rollback();
        conn.release();
        return res.status(400).json({ code: 400, message: '典藏书籍仅VIP用户可借阅' });
      }
      const [rareBorrows] = await conn.query(
        "SELECT COUNT(*) as count FROM borrow_records WHERE user_id = ? AND is_deleted = 0 AND status IN ('borrowed', 'overdue') AND book_type = 'rare'",
        [user_id]
      );
      if (rareBorrows[0].count >= MAX_BORROW_RARE_VIP) {
        await conn.rollback();
        conn.release();
        return res.status(400).json({ code: 400, message: 'VIP用户最多只能借阅1本典藏书籍' });
      }
    }

    // 6. 计算应还日期
    const dueDays = isRare ? DUE_DAYS_RARE : DUE_DAYS_NORMAL;
    const dueDate = new Date();
    dueDate.setDate(dueDate.getDate() + dueDays);

    // 7. 执行借阅
    await conn.query(
      'INSERT INTO borrow_records (user_id, book_id, due_date, book_type) VALUES (?, ?, ?, ?)',
      [user_id, book_id, dueDate, isRare ? 'rare' : 'normal']
    );

    await conn.query(
      'UPDATE books SET available_copies = available_copies - 1 WHERE id = ?',
      [book_id]
    );

    await conn.commit();
    res.json({
      code: 200,
      message: '借阅成功',
      data: {
        due_date: dueDate,
        borrow_days: dueDays,
        book_type: isRare ? 'rare' : 'normal'
      }
    });
  } catch (err) {
    await conn.rollback();
    console.error('借阅失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  } finally {
    conn.release();
  }
});

// 归还图书（自动计算罚金）
router.put('/:id/return', [
  param('id').isInt().withMessage('无效的借阅记录ID'),
  validate
], async (req, res) => {
  const conn = await pool.getConnection();
  try {
    const recordId = req.params.id;
    const userId = req.user.id;

    await conn.beginTransaction();

    // 加锁查询借阅记录（只允许归还自己的借阅，管理员除外）
    let recordQuery = "SELECT br.*, b.is_rare FROM borrow_records br JOIN books b ON br.book_id = b.id WHERE br.id = ? AND br.status IN ('borrowed', 'overdue')";
    const recordParams = [recordId];

    if (req.user.role !== 'admin') {
      recordQuery += ' AND br.user_id = ?';
      recordParams.push(userId);
    }
    recordQuery += ' FOR UPDATE';

    const [records] = await conn.query(recordQuery, recordParams);
    if (records.length === 0) {
      await conn.rollback();
      conn.release();
      return res.status(404).json({ code: 404, message: '借阅记录不存在或已归还' });
    }

    const record = records[0];
    let fine = 0;

    // 计算罚金
    const now = new Date();
    const dueDate = new Date(record.due_date);
    if (now > dueDate) {
      const overdueDays = Math.ceil((now - dueDate) / (1000 * 60 * 60 * 24));
      const fineRate = record.book_type === 'rare' ? FINE_RARE : FINE_NORMAL;
      fine = overdueDays * fineRate;
    }

    await conn.query(
      "UPDATE borrow_records SET status = 'returned', return_date = NOW(), fine = ? WHERE id = ?",
      [fine, recordId]
    );

    await conn.query(
      'UPDATE books SET available_copies = available_copies + 1 WHERE id = ?',
      [record.book_id]
    );

    await conn.commit();

    const message = fine > 0
      ? `归还成功，逾期${Math.ceil((now - dueDate) / (1000 * 60 * 60 * 24))}天，罚金 ¥${fine.toFixed(2)}`
      : '归还成功';

    res.json({ code: 200, message, data: { fine } });
  } catch (err) {
    await conn.rollback();
    console.error('归还失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  } finally {
    conn.release();
  }
});

// 获取用户借阅记录（只能查看自己的，管理员除外）
router.get('/user/:userId', [
  param('userId').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    // 防 IDOR：只能查看自己的记录
    if (req.user.role !== 'admin' && req.user.id !== Number(req.params.userId)) {
      return res.status(403).json({ code: 403, message: '无权查看其他用户的借阅记录' });
    }

    const { status } = req.query;
    let sql = `SELECT br.*, b.title, b.author, b.cover_url, b.isbn, b.is_rare, b.publisher,
               DATEDIFF(br.due_date, NOW()) as days_remaining
               FROM borrow_records br
               JOIN books b ON br.book_id = b.id
               WHERE br.user_id = ? AND br.is_deleted = 0`;
    const params = [req.params.userId];

    if (status) {
      sql += ' AND br.status = ?';
      params.push(status);
    }

    sql += ' ORDER BY br.borrow_date DESC';

    const [rows] = await pool.query(sql, params);

    // 自动更新逾期状态
    for (const row of rows) {
      if (row.status === 'borrowed' && row.days_remaining < 0) {
        await pool.query("UPDATE borrow_records SET status = 'overdue' WHERE id = ?", [row.id]);
        row.status = 'overdue';
      }
    }

    res.json({ code: 200, data: rows });
  } catch (err) {
    console.error('获取借阅记录失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取即将到期提醒（3天内到期 + 已逾期）
router.get('/reminders/:userId', [
  param('userId').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    // 防 IDOR
    if (req.user.role !== 'admin' && req.user.id !== Number(req.params.userId)) {
      return res.status(403).json({ code: 403, message: '无权查看其他用户的提醒' });
    }

    const [rows] = await pool.query(
      `SELECT br.*, b.title, b.author, b.is_rare, b.publisher,
       DATEDIFF(br.due_date, NOW()) as days_remaining
       FROM borrow_records br
       JOIN books b ON br.book_id = b.id
       WHERE br.user_id = ? AND br.is_deleted = 0 AND br.status IN ('borrowed', 'overdue')
       AND DATEDIFF(br.due_date, NOW()) <= 3
       ORDER BY br.due_date ASC`,
      [req.params.userId]
    );
    res.json({ code: 200, data: rows });
  } catch (err) {
    console.error('获取提醒失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取用户罚金汇总
router.get('/fine/:userId', [
  param('userId').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    // 防 IDOR
    if (req.user.role !== 'admin' && req.user.id !== Number(req.params.userId)) {
      return res.status(403).json({ code: 403, message: '无权查看其他用户的罚金' });
    }

    const [totalFine] = await pool.query(
      "SELECT COALESCE(SUM(fine), 0) as total_fine FROM borrow_records WHERE user_id = ? AND is_deleted = 0 AND fine > 0",
      [req.params.userId]
    );
    const [unpaidRecords] = await pool.query(
      `SELECT br.*, b.title, b.author, b.is_rare,
       DATEDIFF(NOW(), br.due_date) as overdue_days
       FROM borrow_records br
       JOIN books b ON br.book_id = b.id
       WHERE br.user_id = ? AND br.is_deleted = 0 AND br.status = 'overdue'
       ORDER BY br.due_date ASC`,
      [req.params.userId]
    );

    let estimatedFine = 0;
    for (const r of unpaidRecords) {
      const days = Math.max(0, r.overdue_days);
      const rate = r.book_type === 'rare' ? FINE_RARE : FINE_NORMAL;
      estimatedFine += days * rate;
    }

    res.json({
      code: 200,
      data: {
        total_paid: totalFine[0].total_fine,
        estimated_current: estimatedFine,
        overdue_records: unpaidRecords
      }
    });
  } catch (err) {
    console.error('获取罚金汇总失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

module.exports = router;
