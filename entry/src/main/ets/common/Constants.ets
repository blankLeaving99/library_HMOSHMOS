// 服务器配置常量
export class Constants {
  // 后端服务地址，使用宿主机实际 IP
  static readonly BASE_URL: string = 'http://10.20.153.115:3000';
  static readonly API_PREFIX: string = '/api';

  // 借阅天数
  static readonly BORROW_DAYS: number = 30;

  // 分页大小
  static readonly PAGE_SIZE: number = 20;
}
