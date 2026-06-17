import { http } from '@kit.NetworkKit';
import { Constants } from '../common/Constants';
import {
  Book, BorrowRecord, BorrowStats, Category, FavoriteItem, FineSummary, SystemStats, UserInfo
} from '../model/DataModel';

// ========== Token 管理 ==========
let authToken: string = '';

export function setAuthToken(token: string): void {
  authToken = token;
}

export function getAuthToken(): string {
  return authToken;
}

export function clearAuthToken(): void {
  authToken = '';
}

// 构建请求头（含 JWT Token）
function buildHeaders(): Object {
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };
  if (authToken) {
    headers['Authorization'] = `Bearer ${authToken}`;
  }
  return headers;
}

// ========== HTTP 请求封装 ==========
function httpGet(url: string): Promise<string> {
  return new Promise<string>((resolve, reject) => {
    const httpRequest = http.createHttp();
    httpRequest.request(
      Constants.BASE_URL + url,
      { method: http.RequestMethod.GET, header: buildHeaders(), connectTimeout: 10000, readTimeout: 10000 },
      (err, data) => {
        if (err) { reject(err); return; }
        resolve(data.result as string);
        httpRequest.destroy();
      }
    );
  });
}

function httpPost(url: string, body: object): Promise<string> {
  return new Promise<string>((resolve, reject) => {
    const httpRequest = http.createHttp();
    httpRequest.request(
      Constants.BASE_URL + url,
      { method: http.RequestMethod.POST, header: buildHeaders(), extraData: JSON.stringify(body), connectTimeout: 10000, readTimeout: 10000 },
      (err, data) => {
        if (err) { reject(err); return; }
        resolve(data.result as string);
        httpRequest.destroy();
      }
    );
  });
}

function httpPut(url: string, body?: object): Promise<string> {
  return new Promise<string>((resolve, reject) => {
    const httpRequest = http.createHttp();
    httpRequest.request(
      Constants.BASE_URL + url,
      { method: http.RequestMethod.PUT, header: buildHeaders(), extraData: body ? JSON.stringify(body) : undefined, connectTimeout: 10000, readTimeout: 10000 },
      (err, data) => {
        if (err) { reject(err); return; }
        resolve(data.result as string);
        httpRequest.destroy();
      }
    );
  });
}

function httpDelete(url: string, body?: object): Promise<string> {
  return new Promise<string>((resolve, reject) => {
    const httpRequest = http.createHttp();
    httpRequest.request(
      Constants.BASE_URL + url,
      { method: http.RequestMethod.DELETE, header: buildHeaders(), extraData: body ? JSON.stringify(body) : undefined, connectTimeout: 10000, readTimeout: 10000 },
      (err, data) => {
        if (err) { reject(err); return; }
        resolve(data.result as string);
        httpRequest.destroy();
      }
    );
  });
}

// ========== 接口定义 ==========
interface LoginBody { student_id: string; password: string; }
interface RegisterBody { name: string; student_id: string; password: string; phone: string; }
interface BorrowBody { book_id: number; }
interface FavoriteBody { book_id: number; }
export interface BookBody { title: string; author: string; publisher: string; isbn: string; category_id: number; description: string; total_copies: number; rating: number; is_rare?: number; }

interface BookListData { list: Book[]; total: number; page: number; pageSize: number; }
interface BookListResult { code: number; data: BookListData; }
interface BookDetailResult { code: number; data: Book; }
interface CategoryListResult { code: number; data: Category[]; }
interface LoginResult { code: number; data: UserInfo; token: string; message: string; }
interface UserResult { code: number; data: UserInfo; }
interface StatsResult { code: number; data: BorrowStats; }
interface SystemStatsResult { code: number; data: SystemStats; }
export interface ApiCodeResult { code: number; message: string; data?: number | object; }
interface BorrowListResult { code: number; data: BorrowRecord[]; }
interface BookListArrayResult { code: number; data: Book[]; }
interface FavoriteListResult { code: number; data: FavoriteItem[]; }
interface CheckFavData { isFavorite: boolean; }
interface CheckFavResult { code: number; data: CheckFavData; }
interface UserListResult { code: number; data: UserInfo[]; }
interface HasQuestionsData { hasQuestions: boolean; }
interface HasQuestionsResult { code: number; data: HasQuestionsData; }
interface SecurityQuestionsData { question1: string; question2: string; question3: string; }
interface SecurityQuestionsResult { code: number; data: SecurityQuestionsData; message?: string; }
interface SecurityQuestionsBody { question1: string; answer1: string; question2: string; answer2: string; question3: string; answer3: string; }
interface ResetPasswordBody { student_id: string; answer1: string; answer2: string; answer3: string; new_password: string; }
interface FineSummaryResult { code: number; data: FineSummary; }
interface BorrowRemindersResult { code: number; data: BorrowRecord[]; }
interface SetVipBody { is_vip: boolean; }
interface BatchImportBody { books: BookBody[]; }

// 评论相关接口
export class ReviewItem {
  id: number = 0;
  user_id: number = 0;
  book_id: number = 0;
  parent_id: number = 0;
  rating: number = 0;
  content: string = '';
  is_filtered: number = 0;
  filter_reason: string = '';
  status: string = 'visible';
  created_at: string = '';
  updated_at: string = '';
  user_name: string = '';
  student_id: string = '';
  is_vip: number = 0;
  replies: ReviewItem[] = [];
}

interface ReviewData {
  reviews: ReviewItem[];
  avg_rating: string;
  review_count: number;
}

interface ReviewResult { code: number; data: ReviewData; message?: string; }
interface SubmitReviewBody { book_id: number; rating: number; content: string; }
interface SubmitReplyBody { book_id: number; parent_id: number; content: string; }
interface UpdateReviewBody { content: string; rating?: number; }
interface BanStatus { banned: boolean; remainingDays?: number; reason?: string; banCount?: number; }
interface BanStatusResult { code: number; data: BanStatus; }
interface ReviewListResult { code: number; data: ReviewItem[]; }
interface UpdateReviewStatusBody { status: string; }

// ========== API 接口 ==========
export class ApiService {
  // ===== 图书 =====
  static async getBooks(page: number = 1, pageSize: number = 20, categoryId?: number, keyword?: string,
      publisher?: string, author?: string, bookType?: string): Promise<BookListResult> {
    let url = `/api/books?page=${page}&pageSize=${pageSize}`;
    if (categoryId) { url += `&category_id=${categoryId}`; }
    if (keyword) { url += `&keyword=${encodeURIComponent(keyword)}`; }
    if (publisher) { url += `&publisher=${encodeURIComponent(publisher)}`; }
    if (author) { url += `&author=${encodeURIComponent(author)}`; }
    if (bookType) { url += `&book_type=${bookType}`; }
    return JSON.parse(await httpGet(url)) as BookListResult;
  }

  static async getBookDetail(id: number): Promise<BookDetailResult> {
    return JSON.parse(await httpGet(`/api/books/${id}`)) as BookDetailResult;
  }

  static async getCategories(): Promise<CategoryListResult> {
    return JSON.parse(await httpGet('/api/books/categories')) as CategoryListResult;
  }

  // ===== 用户 =====
  static async login(studentId: string, password: string): Promise<LoginResult> {
    const body: LoginBody = { student_id: studentId, password: password };
    const result = JSON.parse(await httpPost('/api/users/login', body)) as LoginResult;
    // 登录成功后自动保存 Token
    if (result.code === 200 && result.token) {
      setAuthToken(result.token);
    }
    return result;
  }

  static async register(name: string, studentId: string, password: string, phone: string): Promise<ApiCodeResult> {
    const body: RegisterBody = { name: name, student_id: studentId, password: password, phone: phone };
    return JSON.parse(await httpPost('/api/users/register', body)) as ApiCodeResult;
  }

  static async getUserInfo(id: number): Promise<UserResult> {
    return JSON.parse(await httpGet(`/api/users/${id}`)) as UserResult;
  }

  static async getUserStats(id: number): Promise<StatsResult> {
    return JSON.parse(await httpGet(`/api/users/${id}/stats`)) as StatsResult;
  }

  // ===== 借阅 =====
  static async borrowBook(bookId: number): Promise<ApiCodeResult> {
    const body: BorrowBody = { book_id: bookId };
    return JSON.parse(await httpPost('/api/borrows', body)) as ApiCodeResult;
  }

  static async returnBook(recordId: number): Promise<ApiCodeResult> {
    return JSON.parse(await httpPut(`/api/borrows/${recordId}/return`)) as ApiCodeResult;
  }

  static async getBorrowRecords(userId: number, status?: string): Promise<BorrowListResult> {
    let url = `/api/borrows/user/${userId}`;
    if (status) { url += `?status=${status}`; }
    return JSON.parse(await httpGet(url)) as BorrowListResult;
  }

  // ===== 推荐 =====
  static async getRecommendations(userId: number): Promise<BookListArrayResult> {
    return JSON.parse(await httpGet(`/api/recommend/${userId}`)) as BookListArrayResult;
  }

  // ===== 收藏 =====
  static async getFavorites(userId: number): Promise<FavoriteListResult> {
    return JSON.parse(await httpGet(`/api/favorites/user/${userId}`)) as FavoriteListResult;
  }

  static async addFavorite(bookId: number): Promise<ApiCodeResult> {
    const body: FavoriteBody = { book_id: bookId };
    return JSON.parse(await httpPost('/api/favorites', body)) as ApiCodeResult;
  }

  static async removeFavorite(bookId: number): Promise<ApiCodeResult> {
    const body: FavoriteBody = { book_id: bookId };
    return JSON.parse(await httpDelete('/api/favorites', body)) as ApiCodeResult;
  }

  static async checkFavorite(userId: number, bookId: number): Promise<CheckFavResult> {
    return JSON.parse(await httpGet(`/api/favorites/check/${userId}/${bookId}`)) as CheckFavResult;
  }

  // ===== 管理员 =====
  static async getSystemStats(): Promise<SystemStatsResult> {
    return JSON.parse(await httpGet('/api/admin/stats')) as SystemStatsResult;
  }

  static async getAllBorrows(status?: string): Promise<BorrowListResult> {
    let url = '/api/admin/borrows';
    if (status) { url += `?status=${status}`; }
    return JSON.parse(await httpGet(url)) as BorrowListResult;
  }

  static async getAllUsers(): Promise<UserListResult> {
    return JSON.parse(await httpGet('/api/admin/users')) as UserListResult;
  }

  static async addBook(book: BookBody): Promise<ApiCodeResult> {
    return JSON.parse(await httpPost('/api/admin/books', book)) as ApiCodeResult;
  }

  static async updateBook(id: number, book: BookBody): Promise<ApiCodeResult> {
    return JSON.parse(await httpPut(`/api/admin/books/${id}`, book)) as ApiCodeResult;
  }

  static async deleteBook(id: number): Promise<ApiCodeResult> {
    return JSON.parse(await httpDelete(`/api/admin/books/${id}`)) as ApiCodeResult;
  }

  // ===== 安全问题 & 密码重置 =====
  static async checkHasQuestions(studentId: string): Promise<HasQuestionsResult> {
    return JSON.parse(await httpGet(`/api/users/check-questions/${studentId}`)) as HasQuestionsResult;
  }

  static async getSecurityQuestions(studentId: string): Promise<SecurityQuestionsResult> {
    return JSON.parse(await httpGet(`/api/users/security-questions/${studentId}`)) as SecurityQuestionsResult;
  }

  static async setSecurityQuestions(q1: string, a1: string, q2: string, a2: string, q3: string, a3: string): Promise<ApiCodeResult> {
    const body: SecurityQuestionsBody = { question1: q1, answer1: a1, question2: q2, answer2: a2, question3: q3, answer3: a3 };
    return JSON.parse(await httpPost('/api/users/security-questions', body)) as ApiCodeResult;
  }

  static async resetPassword(studentId: string, a1: string, a2: string, a3: string, newPassword: string): Promise<ApiCodeResult> {
    const body: ResetPasswordBody = { student_id: studentId, answer1: a1, answer2: a2, answer3: a3, new_password: newPassword };
    return JSON.parse(await httpPost('/api/users/reset-password', body)) as ApiCodeResult;
  }

  static async adminResetPassword(userId: number): Promise<ApiCodeResult> {
    return JSON.parse(await httpPut(`/api/admin/users/${userId}/reset-password`)) as ApiCodeResult;
  }

  // ===== 借阅提醒 & 罚金 =====
  static async getBorrowReminders(userId: number): Promise<BorrowRemindersResult> {
    return JSON.parse(await httpGet(`/api/borrows/reminders/${userId}`)) as BorrowRemindersResult;
  }

  static async getFineSummary(userId: number): Promise<FineSummaryResult> {
    return JSON.parse(await httpGet(`/api/borrows/fine/${userId}`)) as FineSummaryResult;
  }

  // ===== 管理员VIP管理 =====
  static async adminSetVip(userId: number, isVip: boolean): Promise<ApiCodeResult> {
    const body: SetVipBody = { is_vip: isVip };
    return JSON.parse(await httpPut(`/api/admin/users/${userId}/set-vip`, body)) as ApiCodeResult;
  }

  // ===== 数据导出 =====
  static getExportUrl(type: string): string {
    return `${Constants.BASE_URL}/api/admin/export/${type}`;
  }

  // ===== 批量导入 =====
  static async batchImportBooks(books: BookBody[]): Promise<ApiCodeResult> {
    const body: BatchImportBody = { books };
    return JSON.parse(await httpPost('/api/admin/books/batch', body)) as ApiCodeResult;
  }

  // ===== 管理员删除借阅记录 =====
  static async adminDeleteBorrowRecord(recordId: number): Promise<ApiCodeResult> {
    return JSON.parse(await httpDelete(`/api/admin/borrows/${recordId}`)) as ApiCodeResult;
  }

  // ===== 管理员恢复借阅记录 =====
  static async adminRestoreBorrowRecord(recordId: number): Promise<ApiCodeResult> {
    const emptyBody: Record<string, number> = {};
    return JSON.parse(await httpPut(`/api/admin/borrows/${recordId}/restore`, emptyBody)) as ApiCodeResult;
  }

  // ===== 管理员获取回收站 =====
  static async getDeletedBorrows(): Promise<BorrowListResult> {
    return JSON.parse(await httpGet('/api/admin/borrows?deleted=1')) as BorrowListResult;
  }

  // ===== 评论系统 =====
  static async getBookReviews(bookId: number): Promise<ReviewResult> {
    return JSON.parse(await httpGet(`/api/reviews/book/${bookId}`)) as ReviewResult;
  }

  static async submitReview(bookId: number, rating: number, content: string): Promise<ApiCodeResult> {
    const body: SubmitReviewBody = { book_id: bookId, rating, content };
    return JSON.parse(await httpPost('/api/reviews', body)) as ApiCodeResult;
  }

  static async submitReply(bookId: number, parentId: number, content: string): Promise<ApiCodeResult> {
    const body: SubmitReplyBody = { book_id: bookId, parent_id: parentId, content };
    return JSON.parse(await httpPost('/api/reviews/reply', body)) as ApiCodeResult;
  }

  static async updateReview(reviewId: number, content: string, rating?: number): Promise<ApiCodeResult> {
    const body: UpdateReviewBody = { content, rating };
    return JSON.parse(await httpPut(`/api/reviews/${reviewId}`, body)) as ApiCodeResult;
  }

  static async deleteReview(reviewId: number): Promise<ApiCodeResult> {
    return JSON.parse(await httpDelete(`/api/reviews/${reviewId}`)) as ApiCodeResult;
  }

  static async checkBanStatus(userId: number): Promise<BanStatusResult> {
    return JSON.parse(await httpGet(`/api/reviews/ban-status/${userId}`)) as BanStatusResult;
  }

  // ===== 管理员评论管理 =====
  static async adminDeleteReview(reviewId: number): Promise<ApiCodeResult> {
    return JSON.parse(await httpDelete(`/api/reviews/admin/${reviewId}`)) as ApiCodeResult;
  }

  static async updateReviewStatus(reviewId: number, status: string): Promise<ApiCodeResult> {
    const body: UpdateReviewStatusBody = { status: status };
    return JSON.parse(await httpPut(`/api/reviews/admin/${reviewId}/status`, body)) as ApiCodeResult;
  }

  static async getBanList(): Promise<ApiCodeResult> {
    return JSON.parse(await httpGet('/api/reviews/admin/bans')) as ApiCodeResult;
  }

  static async unbanUser(userId: number): Promise<ApiCodeResult> {
    return JSON.parse(await httpPut(`/api/reviews/admin/unban/${userId}`)) as ApiCodeResult;
  }

  // ===== 登出 =====
  static logout(): void {
    clearAuthToken();
  }
}
