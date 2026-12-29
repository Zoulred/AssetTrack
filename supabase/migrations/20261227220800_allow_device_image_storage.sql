DROP POLICY IF EXISTS authenticated_read_device_images ON storage.objects;
CREATE POLICY authenticated_read_device_images ON storage.objects
  FOR SELECT TO authenticated
  USING (bucket_id = 'device-images');

DROP POLICY IF EXISTS authenticated_upload_device_images ON storage.objects;
CREATE POLICY authenticated_upload_device_images ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'device-images');

DROP POLICY IF EXISTS authenticated_update_device_images ON storage.objects;
CREATE POLICY authenticated_update_device_images ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'device-images')
  WITH CHECK (bucket_id = 'device-images'); 
