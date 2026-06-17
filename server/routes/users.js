const express = require('express');
const router = express.Router();
const pool = require('../config/db');
const bcrypt = require('bcryptjs');
const { body, param, validationResult } = require('express-validator');
const { authenticate, generateToken } = require('../middleware/auth');

// 输入校验中间件
function validate(req, res, next) {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    return res.status(400).json({ code: 400, message: errors.array()[0].msg });
  }
  next();
}

// 用户登录（学号 + 密码）
router.post('/login', [
  body('student_id').trim().notEmpty().withMessage('学号不能为空'),
  body('password').notEmpty().withMessage('密码不能为空'),
  validate
], async (req, res) => {
  try {
    const { student_id, password } = req.body;

    const [rows] = await pool.query(
      'SELECT id, name, student_id, phone, avatar, role, is_vip, password FROM users WHERE student_id = ?',
      [student_id]
    );

    if (rows.length === 0) {
      return res.status(401).json({ code: 401, message: '学号或密码错误' });
    }

    const user = rows[0];
    const passwordMatch = await bcrypt.compare(password, user.password);
    if (!passwordMatch) {
      return res.status(401).json({ code: 401, message: '学号或密码错误' });
    }

    // 生成 JWT Token
    const token = generateToken(user);

    // 返回用户信息（不含密码）
    const { password: _, ...userInfo } = user;
    res.json({ code: 200, data: userInfo, token, message: '登录成功' });
  } catch (err) {
    console.error('登录失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 用户注册
router.post('/register', [
  body('name').trim().notEmpty().withMessage('姓名不能为空').isLength({ max: 50 }).withMessage('姓名过长'),
  body('student_id').trim().notEmpty().withMessage('学号不能为空').isLength({ max: 20 }).withMessage('学号过长'),
  body('password').notEmpty().withMessage('密码不能为空').isLength({ min: 6 }).withMessage('密码至少6位'),
  body('phone').optional().trim().isLength({ max: 20 }).withMessage('手机号过长'),
  validate
], async (req, res) => {
  try {
    const { name, student_id, password, phone } = req.body;

    // 检查学号是否已存在
    const [existing] = await pool.query('SELECT id FROM users WHERE student_id = ?', [student_id]);
    if (existing.length > 0) {
      return res.status(400).json({ code: 400, message: '该学号已被注册' });
    }

    // 密码哈希
    const hashedPassword = await bcrypt.hash(password, 10);

    const [result] = await pool.query(
      'INSERT INTO users (name, student_id, password, phone, role) VALUES (?, ?, ?, ?, ?)',
      [name, student_id, hashedPassword, phone || '', 'user']
    );

    res.json({ code: 200, message: '注册成功', data: { id: result.insertId } });
  } catch (err) {
    console.error('注册失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 检查用户是否已设置安全问题
router.get('/check-questions/:studentId', [
  param('studentId').trim().notEmpty().withMessage('学号不能为空'),
  validate
], async (req, res) => {
  try {
    const [users] = await pool.query('SELECT id FROM users WHERE student_id = ?', [req.params.studentId]);
    if (users.length === 0) {
      return res.json({ code: 404, message: '用户不存在', data: { hasQuestions: false } });
    }
    const [rows] = await pool.query('SELECT id FROM security_questions WHERE user_id = ?', [users[0].id]);
    res.json({ code: 200, data: { hasQuestions: rows.length > 0 } });
  } catch (err) {
    console.error('检查安全问题失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 根据学号获取安全问题（忘记密码用，只返回问题不返回答案）
router.get('/security-questions/:studentId', [
  param('studentId').trim().notEmpty().withMessage('学号不能为空'),
  validate
], async (req, res) => {
  try {
    const [users] = await pool.query('SELECT id FROM users WHERE student_id = ?', [req.params.studentId]);
    if (users.length === 0) {
      return res.status(404).json({ code: 404, message: '用户不存在' });
    }
    const [rows] = await pool.query(
      'SELECT question1, question2, question3 FROM security_questions WHERE user_id = ?',
      [users[0].id]
    );
    if (rows.length === 0) {
      return res.status(404).json({ code: 404, message: '该用户未设置安全问题' });
    }
    res.json({ code: 200, data: rows[0] });
  } catch (err) {
    console.error('获取安全问题失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 设置/更新安全问题（需要登录）
router.post('/security-questions', authenticate, [
  body('question1').trim().notEmpty().withMessage('问题1不能为空'),
  body('answer1').trim().notEmpty().withMessage('答案1不能为空'),
  body('question2').trim().notEmpty().withMessage('问题2不能为空'),
  body('answer2').trim().notEmpty().withMessage('答案2不能为空'),
  body('question3').trim().notEmpty().withMessage('问题3不能为空'),
  body('answer3').trim().notEmpty().withMessage('答案3不能为空'),
  validate
], async (req, res) => {
  try {
    const userId = req.user.id; // 从 JWT 中获取，防 IDOR
    const { question1, answer1, question2, answer2, question3, answer3 } = req.body;

    // 答案哈希存储
    const hashedAnswer1 = await bcrypt.hash(answer1.trim().toLowerCase(), 10);
    const hashedAnswer2 = await bcrypt.hash(answer2.trim().toLowerCase(), 10);
    const hashedAnswer3 = await bcrypt.hash(answer3.trim().toLowerCase(), 10);

    await pool.query(
      `INSERT INTO security_questions (user_id, question1, answer1, question2, answer2, question3, answer3)
       VALUES (?, ?, ?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE question1=?, answer1=?, question2=?, answer2=?, question3=?, answer3=?`,
      [userId, question1, hashedAnswer1, question2, hashedAnswer2, question3, hashedAnswer3,
       question1, hashedAnswer1, question2, hashedAnswer2, question3, hashedAnswer3]
    );

    res.json({ code: 200, message: '安全问题设置成功' });
  } catch (err) {
    console.error('设置安全问题失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 验证答案并重置密码
router.post('/reset-password', [
  body('student_id').trim().notEmpty().withMessage('学号不能为空'),
  body('answer1').trim().notEmpty().withMessage('答案1不能为空'),
  body('answer2').trim().notEmpty().withMessage('答案2不能为空'),
  body('answer3').trim().notEmpty().withMessage('答案3不能为空'),
  body('new_password').notEmpty().withMessage('新密码不能为空').isLength({ min: 6 }).withMessage('新密码至少6位'),
  validate
], async (req, res) => {
  try {
    const { student_id, answer1, answer2, answer3, new_password } = req.body;

    // 查找用户
    const [users] = await pool.query('SELECT id FROM users WHERE student_id = ?', [student_id]);
    if (users.length === 0) {
      return res.status(404).json({ code: 404, message: '用户不存在' });
    }

    // 获取安全问题答案（哈希后的）
    const [rows] = await pool.query(
      'SELECT answer1, answer2, answer3 FROM security_questions WHERE user_id = ?',
      [users[0].id]
    );
    if (rows.length === 0) {
      return res.status(400).json({ code: 400, message: '该用户未设置安全问题' });
    }

    const sq = rows[0];
    // 逐一验证哈希答案
    const [match1, match2, match3] = await Promise.all([
      bcrypt.compare(answer1.trim().toLowerCase(), sq.answer1),
      bcrypt.compare(answer2.trim().toLowerCase(), sq.answer2),
      bcrypt.compare(answer3.trim().toLowerCase(), sq.answer3)
    ]);

    if (!match1 || !match2 || !match3) {
      return res.status(400).json({ code: 400, message: '答案错误' });
    }

    // 答案正确，重置密码（哈希后存储）
    const hashedPassword = await bcrypt.hash(new_password, 10);
    await pool.query('UPDATE users SET password = ? WHERE id = ?', [hashedPassword, users[0].id]);

    res.json({ code: 200, message: '密码重置成功' });
  } catch (err) {
    console.error('重置密码失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取用户信息（需要登录）
router.get('/:id', authenticate, [
  param('id').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    // 只能查看自己的信息，管理员除外
    if (req.user.role !== 'admin' && req.user.id !== Number(req.params.id)) {
      return res.status(403).json({ code: 403, message: '无权查看其他用户信息' });
    }

    const [rows] = await pool.query(
      'SELECT id, name, student_id, phone, avatar, role, is_vip, created_at FROM users WHERE id = ?',
      [req.params.id]
    );
    if (rows.length === 0) {
      return res.status(404).json({ code: 404, message: '用户不存在' });
    }
    res.json({ code: 200, data: rows[0] });
  } catch (err) {
    console.error('获取用户信息失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取用户借阅统计（需要登录）
router.get('/:id/stats', authenticate, [
  param('id').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    // 只能查看自己的统计，管理员除外
    if (req.user.role !== 'admin' && req.user.id !== Number(req.params.id)) {
      return res.status(403).json({ code: 403, message: '无权查看其他用户统计' });
    }

    const userId = req.params.id;
    const [borrowed] = await pool.query(
      "SELECT COUNT(*) as count FROM borrow_records WHERE user_id = ? AND is_deleted = 0 AND status = 'borrowed'",
      [userId]
    );
    const [returned] = await pool.query(
      "SELECT COUNT(*) as count FROM borrow_records WHERE user_id = ? AND is_deleted = 0 AND status = 'returned'",
      [userId]
    );
    const [overdue] = await pool.query(
      "SELECT COUNT(*) as count FROM borrow_records WHERE user_id = ? AND is_deleted = 0 AND status = 'overdue'",
      [userId]
    );
    const [favorites] = await pool.query(
      "SELECT COUNT(*) as count FROM favorites WHERE user_id = ?",
      [userId]
    );

    res.json({
      code: 200,
      data: {
        borrowed: borrowed[0].count,
        returned: returned[0].count,
        overdue: overdue[0].count,
        favorites: favorites[0].count,
        total: borrowed[0].count + returned[0].count + overdue[0].count
      }
    });
  } catch (err) {
    console.error('获取统计失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

module.exports = router;
