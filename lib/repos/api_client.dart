import 'package:dio/dio.dart';
import 'package:ghiotta_app/models/models.dart';
import 'package:retrofit/retrofit.dart';

part 'api_client.g.dart';

const String selfPath = '/authorized-devices/self';

/// The endpoints of ghiotta-server.
@RestApi(baseUrl: '/api/v1', headers: {'Content-Type': 'application/json'})
abstract class ApiClient {
  factory ApiClient(Dio dio, {String? baseUrl}) = _ApiClient;

  @GET('/devices')
  Future<List<DeviceState>> getDevices();

  @GET('/devices/{id}')
  Future<DeviceState> getDevice(@Path('id') DeviceId id);

  @POST('/devices/{id}/actions')
  Future<void> performDeviceAction(
    @Path('id') DeviceId id,
    @Body() DeviceAction action,
  );

  @PUT('/devices/{id}/name')
  Future<DeviceState> renameDevice(
    @Path('id') DeviceId id,
    @Body() DeviceName name,
  );

  @GET('/presets')
  Future<List<Preset>> getPresets();

  @GET('/presets/{id}')
  Future<Preset> getPreset(@Path('id') int id);

  @POST('/presets')
  Future<Preset> createPreset(@Body() NewPreset preset);

  @PATCH('/presets/{id}')
  Future<Preset> changePreset(@Path('id') int id, @Body() PresetChange change);

  @DELETE('/presets/{id}')
  Future<void> deletePreset(@Path('id') int id);

  /// Answers once every device did, or timed out.
  @POST('/presets/{id}/apply')
  Future<AppliedPreset> applyPreset(
    @Path('id') int id, {
    @DioOptions() Options? options,
  });

  @GET('/matter/status')
  Future<MatterStatus> getMatterStatus();

  /// The server looks for the device for up to 5 minutes.
  @POST('/matter/commission')
  Future<CommissionedNode> commission(
    @Body() CommissionRequest request, {
    @DioOptions() Options? options,
  });

  @DELETE('/matter/nodes/{nodeId}')
  Future<void> removeNode(@Path('nodeId') int nodeId);

  @GET('/authorized-devices')
  Future<List<AuthorizedDevice>> getAuthorizedDevices();

  @POST('/authorized-devices')
  Future<AuthorizedDevice> createAuthorizedDevice(
    @Body() NewAuthorizedDevice device,
  );

  @GET(selfPath)
  Future<AuthorizedDevice> getSelfAuthorizedDevice();

  @GET('/authorized-devices/{id}')
  Future<AuthorizedDevice> getAuthorizedDevice(@Path('id') int id);

  @PATCH('/authorized-devices/{id}')
  Future<AuthorizedDevice> updateAuthorizedDevice(
    @Path('id') int id,
    @Body() PatchAuthorizedDevice patch,
  );

  @DELETE('/authorized-devices/{id}')
  Future<void> deleteAuthorizedDevice(@Path('id') int id);
}
