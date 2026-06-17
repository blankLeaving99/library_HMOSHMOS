const express = require('express');
const router = express.Router();
const pool = require('../config/db');
const { body, param, validationResult } = require('express-validator');
const { authenticate, requireAdmin } = require('../middleware/auth');

// 输入校验中间件
function validate(req, res, next) {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    return res.status(400).json({ code: 400, message: errors.array()[0].msg });
  }
  next();
}

// 封禁天数递增规则
const BAN_DAYS_SEQUENCE = [1, 3, 5, 7, 10, 30, 60, 100];

// 获取敏感词列表
async function getSensitiveWords(conn) {
  const [words] = await conn.query('SELECT word, level FROM sensitive_words');
  return words;
}

// 改进的敏感词检测（支持 Unicode 转义绕过、大小写、零宽字符）
function detectSensitive(content, sensitiveWords) {
  // 预处理：移除零宽字符、Unicode 变体选择器等干扰字符
  const cleaned = content
    .replace(/[​-‍﻿‎‏‪-‮⁠-⁤⁦-⁩]/g, '')
    .toLowerCase();

  const found = [];
  for (const item of sensitiveWords) {
    const word = item.word.toLowerCase();
    // 支持字符间插入干扰字符的匹配（如 "垃x圾"）
    // 构建正则：每个字符之间允许插入0-2个非字母数字字符
    const pattern = word.split('').map(ch => escapeRegex(ch)).join('[^\\p{L}\\p{N}]{0,2}');
    try {
      const regex = new RegExp(pattern, 'gi');
      if (regex.test(cleaned) || cleaned.includes(word)) {
        found.push({ word: item.word, level: item.level });
      }
    } catch {
      // 正则构建失败时回退到简单匹配
      if (cleaned.includes(word)) {
        found.push({ word: item.word, level: item.level });
      }
    }
  }
  return found;
}

// 正则特殊字符转义
function escapeRegex(str) {
  return str.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

// 检查用户是否被封禁
async function checkUserBan(userId) {
  const [bans] = await pool.query(
    "SELECT * FROM user_bans WHERE user_id = ? AND is_active = 1 AND end_date > NOW() ORDER BY end_date DESC LIMIT 1",
    [userId]
  );
  if (bans.length > 0) {
    const ban = bans[0];
    const endDate = new Date(ban.end_date);
    const now = new Date();
    const remainingDays = Math.ceil((endDate - now) / (1000 * 60 * 60 * 24));
    return { banned: true, remainingDays, reason: ban.reason, banCount: ban.ban_count };
  }
  return { banned: false };
}

// 获取用户一周内被过滤的评论数量
async function getFilteredCountInWeek(userId) {
  const [result] = await pool.query(
    "SELECT COUNT(*) as count FROM reviews WHERE user_id = ? AND is_filtered = 1 AND created_at >= DATE_SUB(NOW(), INTERVAL 7 DAY)",
    [userId]
  );
  return result[0].count;
}

// 执行封禁
async function banUser(userId, reason, conn) {
  const [banHistory] = await conn.query(
    "SELECT ban_count FROM user_bans WHERE user_id = ? ORDER BY ban_count DESC LIMIT 1",
    [userId]
  );

  const banCount = banHistory.length > 0 ? banHistory[0].ban_count + 1 : 1;
  const daysIndex = Math.min(banCount - 1, BAN_DAYS_SEQUENCE.length - 1);
  const banDays = BAN_DAYS_SEQUENCE[daysIndex];

  const endDate = new Date();
  endDate.setDate(endDate.getDate() + banDays);

  await conn.query(
    "INSERT INTO user_bans (user_id, reason, ban_days, ban_count, end_date) VALUES (?, ?, ?, ?, ?)",
    [userId, reason, banDays, banCount, endDate]
  );

  return { banDays, banCount };
}

// 检测并处理敏感词
async function processSensitiveContent(content, userId) {
  const sensitiveWords = await getSensitiveWords(pool);
  const detected = detectSensitive(content, sensitiveWords);

  let isFiltered = false;
  let filterReason = '';
  let finalContent = content;

  if (detected.length > 0) {
    const highLevel = Math.max(...detected.map(d => d.level));

    if (highLevel >= 3) {
      return { allowed: false, message: '评论包含严重不当内容，无法发布', detected };
    }

    if (highLevel >= 2) {
      for (const d of detected) {
        // 用正则替换（支持干扰字符的情况）
        const pattern = d.word.split('').map(ch => escapeRegex(ch)).join('[^\\p{L}\\p{N}]{0,2}');
        try {
          finalContent = finalContent.replace(new RegExp(pattern, 'gi'), '*'.repeat(d.word.length));
        } catch {
          finalContent = finalContent.replace(new RegExp(escapeRegex(d.word), 'gi'), '*'.repeat(d.word.length));
        }
      }
      isFiltered = true;
      filterReason = `包含敏感词：${detected.map(d => d.word).join('、')}`;
    }
  }

  return { allowed: true, content: finalContent, isFiltered, filterReason, detected };
}

// 递归获取评论的回复
async function getReplies(reviewId, conn) {
  const [replies] = await conn.query(
    `SELECT r.*, u.name as user_name, u.student_id, u.is_vip
     FROM reviews r
     JOIN users u ON r.user_id = u.id
     WHERE r.parent_id = ? AND r.status != 'deleted'
     ORDER BY r.created_at ASC`,
    [reviewId]
  );

  for (const reply of replies) {
    reply.replies = await getReplies(reply.id, conn);
  }

  return replies;
}

// ========== 用户接口 ==========

// 获取图书评论（包含回复）— 公开接口
router.get('/book/:bookId', [
  param('bookId').isInt().withMessage('无效的图书ID'),
  validate
], async (req, res) => {
  try {
    const [reviews] = await pool.query(
      `SELECT r.*, u.name as user_name, u.student_id, u.is_vip
       FROM reviews r
       JOIN users u ON r.user_id = u.id
       WHERE r.book_id = ? AND r.parent_id IS NULL AND r.status != 'deleted'
       ORDER BY r.created_at DESC`,
      [req.params.bookId]
    );

    for (const review of reviews) {
      review.replies = await getReplies(review.id, pool);
    }

    const [avgResult] = await pool.query(
      "SELECT AVG(rating) as avg_rating, COUNT(*) as count FROM reviews WHERE book_id = ? AND parent_id IS NULL AND status = 'visible' AND rating IS NOT NULL",
      [req.params.bookId]
    );

    res.json({
      code: 200,
      data: {
        reviews,
        avg_rating: avgResult[0].avg_rating ? Number(avgResult[0].avg_rating).toFixed(1) : '0.0',
        review_count: avgResult[0].count
      }
    });
  } catch (err) {
    console.error('获取评论失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 提交评论（顶级评论，带评分）— 需要登录
router.post('/', authenticate, [
  body('book_id').isInt({ min: 1 }).withMessage('无效的图书ID'),
  body('rating').isInt({ min: 1, max: 5 }).withMessage('评分必须在1-5之间'),
  body('content').trim().isLength({ min: 2, max: 500 }).withMessage('评论内容需2-500字'),
  validate
], async (req, res) => {
  try {
    const { book_id, rating, content } = req.body;
    const user_id = req.user.id; // 从 JWT 获取，防 IDOR

    // 检查用户是否被封禁
    const banStatus = await checkUserBan(user_id);
    if (banStatus.banned) {
      return res.status(403).json({
        code: 403,
        message: `您已被封禁，还有${banStatus.remainingDays}天解封。原因：${banStatus.reason}`
      });
    }

    // 检查是否已评论过此书（排除已删除的评论）
    const [existing] = await pool.query(
      "SELECT id FROM reviews WHERE user_id = ? AND book_id = ? AND parent_id IS NULL AND status != 'deleted'",
      [user_id, book_id]
    );
    if (existing.length > 0) {
      return res.status(400).json({ code: 400, message: '您已经评论过此书，不能重复评论' });
    }

    // 敏感词检测
    const sensitiveResult = await processSensitiveContent(content, user_id);
    if (!sensitiveResult.allowed) {
      return res.status(400).json({ code: 400, message: sensitiveResult.message });
    }

    // 开始事务
    const conn = await pool.getConnection();
    try {
      await conn.beginTransaction();

      // 插入评论
      await conn.query(
        "INSERT INTO reviews (user_id, book_id, rating, content, is_filtered, filter_reason) VALUES (?, ?, ?, ?, ?, ?)",
        [user_id, book_id, rating, sensitiveResult.content, sensitiveResult.isFiltered ? 1 : 0, sensitiveResult.filterReason]
      );

      // 更新图书平均评分
      const [avgResult] = await conn.query(
        "SELECT AVG(rating) as avg FROM reviews WHERE book_id = ? AND parent_id IS NULL AND status = 'visible' AND rating IS NOT NULL",
        [book_id]
      );
      if (avgResult[0].avg) {
        await conn.query(
          "UPDATE books SET rating = ? WHERE id = ?",
          [Number(avgResult[0].avg).toFixed(1), book_id]
        );
      }

      // 如果有敏感词，检查是否需要封禁
      if (sensitiveResult.isFiltered) {
        const filteredCount = await getFilteredCountInWeek(user_id);
        if (filteredCount >= 3) {
          const banResult = await banUser(user_id, '一周内发布过多不当言论', conn);
          await conn.commit();
          return res.json({
            code: 200,
            message: `评论已发布，但包含敏感词已被处理。警告：您一周内已有${filteredCount}次违规，已被封禁${banResult.banDays}天`,
            data: { isFiltered: true, banned: true, banDays: banResult.banDays }
          });
        }
      }

      await conn.commit();

      const message = sensitiveResult.isFiltered
        ? '评论已发布，但包含敏感词已被自动过滤'
        : '评论发布成功';

      res.json({ code: 200, message, data: { isFiltered: sensitiveResult.isFiltered } });
    } catch (e) {
      await conn.rollback();
      throw e;
    } finally {
      conn.release();
    }
  } catch (err) {
    console.error('提交评论失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 提交回复 — 需要登录
router.post('/reply', authenticate, [
  body('book_id').isInt({ min: 1 }).withMessage('无效的图书ID'),
  body('parent_id').isInt({ min: 1 }).withMessage('无效的父评论ID'),
  body('content').trim().isLength({ min: 2, max: 300 }).withMessage('回复内容需2-300字'),
  validate
], async (req, res) => {
  try {
    const { book_id, parent_id, content } = req.body;
    const user_id = req.user.id; // 从 JWT 获取，防 IDOR

    // 检查用户是否被封禁
    const banStatus = await checkUserBan(user_id);
    if (banStatus.banned) {
      return res.status(403).json({
        code: 403,
        message: `您已被封禁，还有${banStatus.remainingDays}天解封`
      });
    }

    // 检查父评论是否存在
    const [parent] = await pool.query(
      "SELECT id FROM reviews WHERE id = ? AND status != 'deleted'",
      [parent_id]
    );
    if (parent.length === 0) {
      return res.status(404).json({ code: 404, message: '父评论不存在' });
    }

    // 敏感词检测
    const sensitiveResult = await processSensitiveContent(content, user_id);
    if (!sensitiveResult.allowed) {
      return res.status(400).json({ code: 400, message: sensitiveResult.message });
    }

    // 插入回复（回复没有评分）
    await pool.query(
      "INSERT INTO reviews (user_id, book_id, parent_id, content, is_filtered, filter_reason) VALUES (?, ?, ?, ?, ?, ?)",
      [user_id, book_id, parent_id, sensitiveResult.content, sensitiveResult.isFiltered ? 1 : 0, sensitiveResult.filterReason]
    );

    // 检查是否需要封禁
    if (sensitiveResult.isFiltered) {
      const filteredCount = await getFilteredCountInWeek(user_id);
      if (filteredCount >= 3) {
        const conn = await pool.getConnection();
        try {
          await conn.beginTransaction();
          const banResult = await banUser(user_id, '一周内发布过多不当言论', conn);
          await conn.commit();
          return res.json({
            code: 200,
            message: `回复已发布，但您已被封禁${banResult.banDays}天`,
            data: { banned: true, banDays: banResult.banDays }
          });
        } finally {
          conn.release();
        }
      }
    }

    res.json({ code: 200, message: '回复成功' });
  } catch (err) {
    console.error('提交回复失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 修改评论 — 需要登录
router.put('/:reviewId', authenticate, [
  param('reviewId').isInt().withMessage('无效的评论ID'),
  body('content').trim().isLength({ min: 2, max: 500 }).withMessage('评论内容需2-500字'),
  validate
], async (req, res) => {
  try {
    const { content, rating } = req.body;
    const reviewId = req.params.reviewId;
    const user_id = req.user.id; // 从 JWT 获取

    // 检查评论是否存在且属于该用户
    const [review] = await pool.query(
      "SELECT * FROM reviews WHERE id = ? AND user_id = ? AND status != 'deleted'",
      [reviewId, user_id]
    );

    if (review.length === 0) {
      return res.status(403).json({ code: 403, message: '评论不存在或无权修改' });
    }

    // 敏感词检测
    const sensitiveResult = await processSensitiveContent(content, user_id);
    if (!sensitiveResult.allowed) {
      return res.status(400).json({ code: 400, message: sensitiveResult.message });
    }

    // 更新评论
    if (rating !== undefined && review[0].parent_id === null) {
      // 顶级评论可以修改评分
      await pool.query(
        "UPDATE reviews SET content = ?, rating = ?, is_filtered = ?, filter_reason = ? WHERE id = ?",
        [sensitiveResult.content, rating, sensitiveResult.isFiltered ? 1 : 0, sensitiveResult.filterReason, reviewId]
      );

      // 重新计算平均评分
      const [avgResult] = await pool.query(
        "SELECT AVG(rating) as avg FROM reviews WHERE book_id = ? AND parent_id IS NULL AND status = 'visible' AND rating IS NOT NULL",
        [review[0].book_id]
      );
      if (avgResult[0].avg) {
        await pool.query(
          "UPDATE books SET rating = ? WHERE id = ?",
          [Number(avgResult[0].avg).toFixed(1), review[0].book_id]
        );
      }
    } else {
      await pool.query(
        "UPDATE reviews SET content = ?, is_filtered = ?, filter_reason = ? WHERE id = ?",
        [sensitiveResult.content, sensitiveResult.isFiltered ? 1 : 0, sensitiveResult.filterReason, reviewId]
      );
    }

    res.json({ code: 200, message: '修改成功' });
  } catch (err) {
    console.error('修改评论失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 删除评论（软删除）— 需要登录
router.delete('/:reviewId', authenticate, [
  param('reviewId').isInt().withMessage('无效的评论ID'),
  validate
], async (req, res) => {
  try {
    const reviewId = req.params.reviewId;
    const user_id = req.user.id;

    // 检查评论是否存在
    const [review] = await pool.query(
      "SELECT * FROM reviews WHERE id = ? AND status != 'deleted'",
      [reviewId]
    );

    if (review.length === 0) {
      return res.status(404).json({ code: 404, message: '评论不存在' });
    }

    // 检查是否是评论作者或管理员
    if (review[0].user_id !== user_id && req.user.role !== 'admin') {
      return res.status(403).json({ code: 403, message: '无权删除此评论' });
    }

    // 软删除评论及其所有子评论
    await pool.query(
      "UPDATE reviews SET status = 'deleted' WHERE id = ? OR parent_id = ?",
      [reviewId, reviewId]
    );

    // 如果是顶级评论，重新计算平均评分
    if (review[0].parent_id === null && review[0].rating) {
      const [avgResult] = await pool.query(
        "SELECT AVG(rating) as avg FROM reviews WHERE book_id = ? AND parent_id IS NULL AND status = 'visible' AND rating IS NOT NULL",
        [review[0].book_id]
      );
      await pool.query(
        "UPDATE books SET rating = ? WHERE id = ?",
        [avgResult[0].avg ? Number(avgResult[0].avg).toFixed(1) : 0, review[0].book_id]
      );
    }

    res.json({ code: 200, message: '删除成功' });
  } catch (err) {
    console.error('删除评论失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 检查用户封禁状态 — 需要登录
router.get('/ban-status/:userId', authenticate, [
  param('userId').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    // 防 IDOR
    if (req.user.role !== 'admin' && req.user.id !== Number(req.params.userId)) {
      return res.status(403).json({ code: 403, message: '无权查看其他用户的封禁状态' });
    }

    const banStatus = await checkUserBan(req.params.userId);
    res.json({ code: 200, data: banStatus });
  } catch (err) {
    console.error('检查封禁状态失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// ========== 管理员接口（需要认证 + 管理员权限）==========

// 管理员强制删除评论
router.delete('/admin/:reviewId', authenticate, requireAdmin, [
  param('reviewId').isInt().withMessage('无效的评论ID'),
  validate
], async (req, res) => {
  try {
    const reviewId = req.params.reviewId;

    const [review] = await pool.query(
      "SELECT * FROM reviews WHERE id = ? AND status != 'deleted'",
      [reviewId]
    );

    if (review.length === 0) {
      return res.status(404).json({ code: 404, message: '评论不存在' });
    }

    // 软删除评论及其所有子评论
    await pool.query(
      "UPDATE reviews SET status = 'deleted' WHERE id = ? OR parent_id = ?",
      [reviewId, reviewId]
    );

    // 重新计算平均评分
    if (review[0].parent_id === null && review[0].rating) {
      const [avgResult] = await pool.query(
        "SELECT AVG(rating) as avg FROM reviews WHERE book_id = ? AND parent_id IS NULL AND status = 'visible' AND rating IS NOT NULL",
        [review[0].book_id]
      );
      await pool.query(
        "UPDATE books SET rating = ? WHERE id = ?",
        [avgResult[0].avg ? Number(avgResult[0].avg).toFixed(1) : 0, review[0].book_id]
      );
    }

    res.json({ code: 200, message: '已删除评论及其所有回复' });
  } catch (err) {
    console.error('管理员删除评论失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 管理员隐藏/显示评论
router.put('/admin/:reviewId/status', authenticate, requireAdmin, [
  param('reviewId').isInt().withMessage('无效的评论ID'),
  body('status').isIn(['visible', 'hidden']).withMessage('无效的状态'),
  validate
], async (req, res) => {
  try {
    const { status } = req.body;

    await pool.query('UPDATE reviews SET status = ? WHERE id = ?', [status, req.params.reviewId]);
    res.json({ code: 200, message: '操作成功' });
  } catch (err) {
    console.error('更新评论状态失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取封禁列表
router.get('/admin/bans', authenticate, requireAdmin, async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT ub.*, u.name as user_name, u.student_id
       FROM user_bans ub
       JOIN users u ON ub.user_id = u.id
       WHERE ub.is_active = 1
       ORDER BY ub.end_date DESC`
    );
    res.json({ code: 200, data: rows });
  } catch (err) {
    console.error('获取封禁列表失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 管理员解封用户
router.put('/admin/unban/:userId', authenticate, requireAdmin, [
  param('userId').isInt().withMessage('无效的用户ID'),
  validate
], async (req, res) => {
  try {
    await pool.query(
      "UPDATE user_bans SET is_active = 0 WHERE user_id = ? AND is_active = 1",
      [req.params.userId]
    );

    const [user] = await pool.query('SELECT name FROM users WHERE id = ?', [req.params.userId]);
    const userName = user.length > 0 ? user[0].name : '用户';

    res.json({ code: 200, message: `已解封 ${userName}` });
  } catch (err) {
    console.error('解封失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 获取敏感词列表
router.get('/admin/sensitive-words', authenticate, requireAdmin, async (req, res) => {
  try {
    const [rows] = await pool.query('SELECT * FROM sensitive_words ORDER BY level DESC, id');
    res.json({ code: 200, data: rows });
  } catch (err) {
    console.error('获取敏感词失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 添加敏感词
router.post('/admin/sensitive-words', authenticate, requireAdmin, [
  body('word').trim().notEmpty().withMessage('敏感词不能为空').isLength({ max: 50 }).withMessage('敏感词过长'),
  validate
], async (req, res) => {
  try {
    const { word, level } = req.body;
    await pool.query(
      'INSERT INTO sensitive_words (word, level) VALUES (?, ?) ON DUPLICATE KEY UPDATE level = ?',
      [word, level || 1, level || 1]
    );
    res.json({ code: 200, message: '添加成功' });
  } catch (err) {
    console.error('添加敏感词失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

// 删除敏感词
router.delete('/admin/sensitive-words/:id', authenticate, requireAdmin, [
  param('id').isInt().withMessage('无效的敏感词ID'),
  validate
], async (req, res) => {
  try {
    await pool.query('DELETE FROM sensitive_words WHERE id = ?', [req.params.id]);
    res.json({ code: 200, message: '删除成功' });
  } catch (err) {
    console.error('删除敏感词失败:', err);
    res.status(500).json({ code: 500, message: '服务器错误' });
  }
});

module.exports = router;
