import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/address.dart';
import '../../data/services/address_service.dart';

/// 收货地址控制器
///
/// 职责：
/// 1. 保存当前用户的地址列表 [addresses]（含默认地址，默认地址由后端排在最前）
/// 2. 新增/编辑/删除/设默认请求的调度，成功后统一重新拉取列表，保证与后端一致
/// 3. 响应登录态变化：登录后拉取该账号地址，退出登录后清空本地副本避免串号
///
/// 地址列表不常驻全局使用，采用 Get.put 在路由 binding 中按需创建；
/// 但为支持「结算页选地址」与「我的-收货地址」两处共享，这里注册为 permanent 常驻单例。
class AddressController extends GetxController {
  /// 构造控制器
  ///
  /// [service] 由 InitialBinding 注入。
  AddressController(this._service);

  /// 地址接口服务
  final AddressService _service;

  /// 当前用户地址列表
  final RxList<Address> addresses = <Address>[].obs;

  /// 是否正在加载列表
  final RxBool isLoading = false.obs;

  /// 是否有增删改请求正在进行（防重复点击）
  final RxBool isMutating = false.obs;

  /// 默认地址（列表第一个 is_default 为 true 的项，没有则 null）
  Address? get defaultAddress {
    for (final Address address in addresses) {
      if (address.isDefault) {
        return address;
      }
    }
    return null;
  }

  /// 按 id 查地址，找不到返回 null
  Address? findById(int id) {
    for (final Address address in addresses) {
      if (address.id == id) {
        return address;
      }
    }
    return null;
  }

  /// 登录态变化回调
  ///
  /// 由 InitialBinding 用 ever 监听 AuthController.currentUser 后调用：
  /// 用户为 null 时清空本地地址；非 null 时拉取该账号地址。
  void onUserChanged(dynamic user) {
    if (user == null) {
      addresses.clear();
      return;
    }
    loadAddresses();
  }

  /// 拉取当前用户地址列表
  ///
  /// 失败时静默清空并保留空列表，交由页面空态提示，不抛异常中断流程。
  Future<void> loadAddresses() async {
    isLoading.value = true;
    try {
      final List<Address> list = await _service.fetchAddresses();
      addresses.assignAll(list);
    } on ApiException {
      addresses.clear();
    } catch (_) {
      addresses.clear();
    } finally {
      isLoading.value = false;
    }
  }

  /// 新增地址
  ///
  /// 返回 null 表示成功；返回字符串为可直接展示的中文错误提示。
  /// 成功后重新拉取列表（新增第一条可能自动成为默认，需刷新才能反映到 UI）。
  Future<String?> create({
    required String receiver,
    required String phone,
    required String province,
    required String city,
    required String district,
    required String detail,
    String? tag,
    required bool isDefault,
  }) async {
    if (isMutating.value) {
      return null;
    }
    isMutating.value = true;
    try {
      await _service.createAddress(
        receiver: receiver,
        phone: phone,
        province: province,
        city: city,
        district: district,
        detail: detail,
        tag: tag,
        isDefault: isDefault,
      );
      await loadAddresses();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '保存地址失败，请稍后重试';
    } finally {
      isMutating.value = false;
    }
  }

  /// 编辑地址
  ///
  /// 返回 null 表示成功；返回字符串为可直接展示的中文错误提示。
  /// 成功后重新拉取列表以同步默认标记等变化。
  Future<String?> edit({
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
    if (isMutating.value) {
      return null;
    }
    isMutating.value = true;
    try {
      await _service.updateAddress(
        addressId: addressId,
        receiver: receiver,
        phone: phone,
        province: province,
        city: city,
        district: district,
        detail: detail,
        tag: tag,
        isDefault: isDefault,
      );
      await loadAddresses();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '修改地址失败，请稍后重试';
    } finally {
      isMutating.value = false;
    }
  }

  /// 删除地址
  ///
  /// 返回 null 表示成功；返回字符串为可直接展示的中文错误提示。
  /// 成功后重新拉取列表（删除默认地址后端会自动补位默认）。
  Future<String?> remove(int addressId) async {
    if (isMutating.value) {
      return null;
    }
    isMutating.value = true;
    try {
      await _service.deleteAddress(addressId);
      await loadAddresses();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '删除地址失败，请稍后重试';
    } finally {
      isMutating.value = false;
    }
  }

  /// 设为默认地址
  ///
  /// 返回 null 表示成功；返回字符串为可直接展示的中文错误提示。
  /// 成功后重新拉取列表以同步其他地址的默认标记变化。
  Future<String?> makeDefault(int addressId) async {
    if (isMutating.value) {
      return null;
    }
    isMutating.value = true;
    try {
      await _service.setDefault(addressId);
      await loadAddresses();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '设置默认地址失败，请稍后重试';
    } finally {
      isMutating.value = false;
    }
  }
}
