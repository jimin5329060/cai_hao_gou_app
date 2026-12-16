import '../../core/network/api_client.dart';
import '../models/address.dart';

/// 收货地址接口服务
///
/// 封装后端 `/api/v1/addresses/*` 的 5 个接口：列表、新增、编辑、删除、设默认。
/// 只负责「发请求 + 解析返回」，不持有状态、不做刷新调度（由 AddressController 负责）。
/// 所有接口都需要登录，请求头 token 由 ApiClient 拦截器统一附加；
/// 用户身份从后端 JWT 解析，App 不传也不用关心 user_id。
class AddressService {
  /// 构造地址服务
  ///
  /// [apiClient] 由 GetX 注入，全局复用同一个 Dio 实例。
  AddressService(this._apiClient);

  /// 网络客户端
  final ApiClient _apiClient;

  /// 查询当前用户的全部收货地址（默认地址排在最前）
  Future<List<Address>> fetchAddresses() async {
    final List<dynamic> data = await _apiClient
        .get<List<dynamic>>('/addresses');
    return data
        .whereType<Map<String, dynamic>>()
        .map(Address.fromJson)
        .toList();
  }

  /// 新增收货地址
  ///
  /// 返回值由后端决定（第一条地址会自动设为默认）。
  /// [receiver] 收货人；[phone] 手机号；[province]/[city]/[district] 省市区；
  /// [detail] 详细地址；[tag] 标签；[isDefault] 是否设为默认。
  Future<Address> createAddress({
    required String receiver,
    required String phone,
    required String province,
    required String city,
    required String district,
    required String detail,
    String? tag,
    required bool isDefault,
  }) async {
    final Map<String, dynamic> data = await _apiClient
        .post<Map<String, dynamic>>(
          '/addresses',
          data: <String, dynamic>{
            'receiver': receiver,
            'phone': phone,
            'province': province,
            'city': city,
            'district': district,
            'detail': detail,
            if (tag != null) 'tag': tag,
            'is_default': isDefault,
          },
        );
    return Address.fromJson(data);
  }

  /// 编辑收货地址（只提交需要修改的字段）
  ///
  /// 参数含义同 [createAddress]，[addressId] 为目标地址 id。
  /// 标签传空串表示清除标签。
  Future<Address> updateAddress({
    required int addressId,
    required String receiver,
    required String phone,
    required String province,
    required String city,
    required String district,
    required String detail,
    String? tag,
    required bool isDefault,
  }) async {
    final Map<String, dynamic> data = await _apiClient
        .put<Map<String, dynamic>>(
          '/addresses/$addressId',
          data: <String, dynamic>{
            'receiver': receiver,
            'phone': phone,
            'province': province,
            'city': city,
            'district': district,
            'detail': detail,
            'tag': tag ?? '',
            'is_default': isDefault,
          },
        );
    return Address.fromJson(data);
  }

  /// 将指定地址设为默认（后端会自动取消该用户其他地址的默认标记）
  Future<Address> setDefault(int addressId) async {
    final Map<String, dynamic> data = await _apiClient
        .patch<Map<String, dynamic>>('/addresses/$addressId/default');
    return Address.fromJson(data);
  }

  /// 删除收货地址（删除默认地址后后端会自动把最新一条补位为默认）
  Future<void> deleteAddress(int addressId) async {
    // 后端返回 204 无响应体，这里用 dynamic 接收，避免对 null 做具体类型强转
    await _apiClient.delete<dynamic>('/addresses/$addressId');
  }
}
