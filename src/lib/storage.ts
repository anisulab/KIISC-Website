import { supabase } from '@/integrations/supabase/client';
import { PUBLIC_BUCKET } from './content';

export const MAX_UPLOAD_BYTES = 5 * 1024 * 1024;
export const IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp'];
export const DOCUMENT_TYPES = [...IMAGE_TYPES, 'application/pdf'];
export type PublicFolder = 'notices' | 'events' | 'gallery' | 'documents' | 'branding' | 'teachers';

const EXTENSIONS: Record<string, string> = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
  'application/pdf': 'pdf',
};

/** Returns an error key, or null when the file is acceptable. Storage enforces the same limits server-side. */
export function checkFile(file: File, allowed: string[]): 'tooLarge' | 'badType' | 'imageOnly' | null {
  if (!allowed.includes(file.type)) return allowed.includes('application/pdf') ? 'badType' : 'imageOnly';
  if (file.size > MAX_UPLOAD_BYTES) return 'tooLarge';
  return null;
}

/**
 * Shrinks a photo in the browser so its longer side is at most `maxSide` pixels
 * and re-encodes it as JPEG (phone photos are often larger than the 5 MB limit).
 * Also removes location and camera details embedded in the original file.
 * Returns the original file if the browser cannot decode it.
 */
export async function shrinkImage(file: File, maxSide = 800): Promise<File> {
  if (!IMAGE_TYPES.includes(file.type)) return file;
  try {
    const bitmap = await createImageBitmap(file);
    const scale = Math.min(1, maxSide / Math.max(bitmap.width, bitmap.height));
    const canvas = document.createElement('canvas');
    canvas.width = Math.round(bitmap.width * scale);
    canvas.height = Math.round(bitmap.height * scale);
    const ctx = canvas.getContext('2d');
    if (!ctx) return file;
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
    bitmap.close();
    const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/jpeg', 0.85));
    return blob ? new File([blob], 'photo.jpg', { type: 'image/jpeg' }) : file;
  } catch {
    return file;
  }
}

/** Uploads to the PUBLIC bucket under a random name (the original filename is not exposed). */
export async function uploadPublicFile(folder: PublicFolder, file: File) {
  if (!supabase) throw new Error('Backend not configured');
  const path = `${folder}/${crypto.randomUUID()}.${EXTENSIONS[file.type] ?? 'bin'}`;
  const { error } = await supabase.storage.from(PUBLIC_BUCKET).upload(path, file, {
    contentType: file.type,
    cacheControl: '31536000',
    upsert: false,
  });
  if (error) throw error;
  return path;
}

/**
 * Opens a file from a PRIVATE bucket through a 5-minute signed URL.
 * The tab is opened synchronously (avoids popup blockers), then pointed at the URL.
 * Returns false when the link could not be created (no permission or missing file).
 */
export async function openPrivateFile(bucket: string, path: string) {
  if (!supabase) return false;
  const tab = window.open('', '_blank');
  if (tab) tab.opener = null;
  const { data, error } = await supabase.storage.from(bucket).createSignedUrl(path, 300);
  if (error || !data) {
    tab?.close();
    return false;
  }
  if (tab) tab.location.href = data.signedUrl;
  else window.location.assign(data.signedUrl);
  return true;
}

/** Uploads to a PRIVATE bucket under `<folder>/<random>.<ext>`. */
export async function uploadPrivateFile(bucket: string, folder: string, file: File) {
  if (!supabase) throw new Error('Backend not configured');
  const path = `${folder}/${crypto.randomUUID()}.${EXTENSIONS[file.type] ?? 'bin'}`;
  const { error } = await supabase.storage.from(bucket).upload(path, file, { contentType: file.type, upsert: false });
  if (error) throw error;
  return path;
}

/** Best-effort removal of a replaced or orphaned file. */
export async function removePublicFile(path: string | null | undefined) {
  // Files shipped with the website ("/...") are not in storage.
  if (!supabase || !path || path.startsWith('/')) return;
  await supabase.storage.from(PUBLIC_BUCKET).remove([path]);
}
