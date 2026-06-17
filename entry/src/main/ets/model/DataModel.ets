// 图书分类
export class Category {
  id: number = 0;
  name: string = '';
  description: string = '';
}

// 图书
export class Book {
  id: number = 0;
  title: string = '';
  author: string = '';
  publisher: string = '';
  isbn: string = '';
  category_id: number = 0;
  category_name: string = '';
  cover_url: string = '';
  description: string = '';
  total_copies: number = 0;
  available_copies: number = 0;
  rating: number = 0;
  is_rare: number = 0; // 0=普通, 1=典藏
}

// 用户
export class UserInfo {
  id: number = 0;
  name: string = '';
  student_id: string = '';
  phone: string = '';
  avatar: string = '';
  role: string = 'user'; // admin 或 user
  is_vip: number = 0; // 0=普通, 1=VIP
}

// 借阅记录
export class BorrowRecord {
  id: number = 0;
  user_id: number = 0;
  book_id: number = 0;
  borrow_date: string = '';
  due_date: string = '';
  return_date: string = '';
  status: string = ''; // borrowed, returned, overdue
  title: string = '';
  author: string = '';
  cover_url: string = '';
  isbn: string = '';
  publisher: string = '';
  is_rare: number = 0;
  book_type: string = 'normal'; // normal, rare
  fine: number = 0;
  days_remaining: number = 0;
  user_name: string = '';
  student_id: string = '';
}

// 借阅统计
export class BorrowStats {
  borrowed: number = 0;
  returned: number = 0;
  overdue: number = 0;
  favorites: number = 0;
  total: number = 0;
}

// 罚金汇总
export class FineSummary {
  total_paid: number = 0;
  estimated_current: number = 0;
  overdue_records: BorrowRecord[] = [];
}

// 系统统计
export class SystemStats {
  totalBooks: number = 0;
  totalUsers: number = 0;
  borrowedCount: number = 0;
  overdueCount: number = 0;
  returnedCount: number = 0;
  totalCategories: number = 0;
  totalBorrows: number = 0;
}

// 收藏
export class FavoriteItem {
  favorite_id: number = 0;
  favorite_date: string = '';
  id: number = 0;
  title: string = '';
  author: string = '';
  publisher: string = '';
  isbn: string = '';
  category_id: number = 0;
  category_name: string = '';
  description: string = '';
  total_copies: number = 0;
  available_copies: number = 0;
  rating: number = 0;
}

// 分类颜色映射
export class CategoryColor {
  static getColor(categoryId: number): [ResourceColor, number][] {
    const colorMap: Record<number, [ResourceColor, number][]> = {
      1: [['#1565C0', 0.0], ['#42A5F5', 1.0]],  // 计算机科学
      2: [['#AD1457', 0.0], ['#F06292', 1.0]],  // 文学小说
      3: [['#4E342E', 0.0], ['#8D6E63', 1.0]],  // 历史传记
      4: [['#2E7D32', 0.0], ['#66BB6A', 1.0]],  // 自然科学
      5: [['#E65100', 0.0], ['#FFA726', 1.0]],  // 经济管理
      6: [['#6A1B9A', 0.0], ['#AB47BC', 1.0]],  // 艺术设计
      7: [['#37474F', 0.0], ['#78909C', 1.0]],  // 哲学思想
      8: [['#00838F', 0.0], ['#26C6DA', 1.0]],  // 外语学习
    };
    return colorMap[categoryId] || [['#455A64', 0.0], ['#90A4AE', 1.0]];
  }

  static getEmoji(categoryId: number): string {
    const emojiMap: Record<number, string> = {
      1: '💻', 2: '📖', 3: '📜', 4: '🔬',
      5: '📊', 6: '🎨', 7: '🧠', 8: '🌍',
    };
    return emojiMap[categoryId] || '📚';
  }
}
