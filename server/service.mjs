import { DatabaseSync } from 'node:sqlite';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';

export class InputError extends Error {
  constructor(message, status = 422) { super(message); this.status = status; }
}
export const dentists = Object.freeze([
  Object.freeze({ id: 'teste-a', name: 'Profissional de teste A', address: 'Endereço fictício da unidade A', active: true }),
  Object.freeze({ id: 'teste-b', name: 'Profissional de teste B', address: 'Endereço fictício da unidade B', active: true }),
]);
const hash = value => createHash('sha256').update(value).digest('hex');
const clean = (value, max) => typeof value === 'string' ? value.trim().replace(/[\u0000-\u001f]/g, ' ').slice(0, max) : '';
const identifier = value => typeof value === 'string' && /^[A-Za-z0-9_-]{16,64}$/.test(value);

export function validateRequest(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input)) throw new InputError('Dados inválidos.');
  const name = clean(input.name, 100), address = clean(input.address, 200), phone = clean(input.phone, 30);
  if (name.length < 2) throw new InputError('Informe um nome de teste com pelo menos duas letras.');
  if (address.length < 5) throw new InputError('Informe um endereço fictício com pelo menos cinco caracteres.');
  if (!/^[+()\d\s.-]+$/.test(phone) || !/^\d{10,15}$/.test(phone.replace(/\D/g, ''))) throw new InputError('Informe um telefone de teste com 10 a 15 dígitos.');
  if (!identifier(input.submissionId)) throw new InputError('Identificador de envio inválido.');
  const photos = input.photos ?? [];
  if (!Array.isArray(photos) || photos.length > 3) throw new InputError('Use no máximo três imagens de teste.');
  const normalizedPhotos = photos.map(photo => {
    if (!photo || typeof photo.base64 !== 'string' || !/^[A-Za-z0-9+/]*={0,2}$/.test(photo.base64) || photo.base64.length % 4 !== 0) throw new InputError('Imagem inválida.');
    const bytes = Buffer.from(photo.base64, 'base64');
    if (!bytes.length || bytes.length > 1024 * 1024) throw new InputError('Cada imagem deve ter até 1 MB.');
    const png = bytes.subarray(0, 8).equals(Buffer.from([137,80,78,71,13,10,26,10]));
    const jpeg = bytes.length >= 4 && bytes[0] === 255 && bytes[1] === 216 && bytes[2] === 255 && bytes.at(-2) === 255 && bytes.at(-1) === 217;
    if (!png && !jpeg) throw new InputError('Use uma imagem JPEG ou PNG.');
    return { bytes, type: png ? 'image/png' : 'image/jpeg' };
  });
  return { submissionId: input.submissionId, name, address, phone, photos: normalizedPhotos };
}

export function openService(file, now = () => Date.now()) {
  if (file !== ':memory:') mkdirSync(dirname(file), { recursive: true });
  const db = new DatabaseSync(file);
  db.exec(`PRAGMA foreign_keys=ON; PRAGMA journal_mode=WAL; PRAGMA busy_timeout=3000;
    CREATE TABLE IF NOT EXISTS sessions(id TEXT PRIMARY KEY, token_hash TEXT UNIQUE NOT NULL, expires_at INTEGER NOT NULL);
    CREATE TABLE IF NOT EXISTS requests(id TEXT PRIMARY KEY, session_id TEXT NOT NULL REFERENCES sessions(id), submission_id TEXT NOT NULL,
      name TEXT NOT NULL, address TEXT NOT NULL, phone TEXT NOT NULL, payload_hash TEXT NOT NULL, created_at INTEGER NOT NULL, status TEXT NOT NULL,
      dentist_id TEXT, UNIQUE(session_id, submission_id));
    CREATE TABLE IF NOT EXISTS photos(id TEXT PRIMARY KEY, request_id TEXT NOT NULL REFERENCES requests(id), type TEXT NOT NULL, body BLOB NOT NULL);
    CREATE TABLE IF NOT EXISTS reviews(request_id TEXT PRIMARY KEY REFERENCES requests(id), dentist_id TEXT NOT NULL,
      dentist_rating INTEGER NOT NULL CHECK(dentist_rating BETWEEN 1 AND 5), app_rating INTEGER NOT NULL CHECK(app_rating BETWEEN 1 AND 5),
      dentist_comment TEXT NOT NULL, app_comment TEXT NOT NULL, created_at INTEGER NOT NULL);
    PRAGMA user_version=1;`);
  const transaction = action => {
    db.exec('BEGIN IMMEDIATE');
    try { const result = action(); db.exec('COMMIT'); return result; }
    catch (error) { db.exec('ROLLBACK'); throw error; }
  };
  const owned = (session, id) => {
    const request = db.prepare('SELECT * FROM requests WHERE id=? AND session_id=?').get(id, session);
    if (!request) throw new InputError('Solicitação não encontrada.', 404);
    return request;
  };
  const present = request => ({ id: request.id, name: request.name, address: request.address, phone: request.phone,
    createdAt: request.created_at, status: request.status, dentistId: request.dentist_id,
    photoCount: db.prepare('SELECT count(*) AS total FROM photos WHERE request_id=?').get(request.id).total,
    photos: db.prepare('SELECT id,type FROM photos WHERE request_id=? ORDER BY id').all(request.id),
    environment: 'local-test' });
  return {
    createSession() {
      const token = randomBytes(32).toString('base64url'), id = randomUUID(), expiresAt = now() + 8 * 60 * 60 * 1000;
      db.prepare('INSERT INTO sessions VALUES(?,?,?)').run(id, hash(token), expiresAt);
      return { token, expiresAt, environment: 'local-test' };
    },
    authenticate(token) {
      if (typeof token !== 'string' || !/^[A-Za-z0-9_-]{43}$/.test(token)) throw new InputError('Inicie uma sessão local.', 401);
      const session = db.prepare('SELECT id FROM sessions WHERE token_hash=? AND expires_at>?').get(hash(token), now());
      if (!session) throw new InputError('Sessão encerrada. Inicie novamente.', 401);
      return session.id;
    },
    endSession(session) { db.prepare('UPDATE sessions SET expires_at=0 WHERE id=?').run(session); },
    createRequest(session, input) {
      const data = validateRequest(input);
      const fingerprint = hash(JSON.stringify({name:data.name,address:data.address,phone:data.phone,photos:data.photos.map(photo=>({type:photo.type,hash:hash(photo.bytes)}))}));
      return transaction(() => {
        const existing = db.prepare('SELECT * FROM requests WHERE session_id=? AND submission_id=?').get(session, data.submissionId);
        if (existing) {
          if(existing.payload_hash !== fingerprint) throw new InputError('Este envio já foi registrado com outros dados. Inicie uma nova solicitação.',409);
          return { request: present(existing), created: false };
        }
        const id = randomUUID();
        db.prepare('INSERT INTO requests(id,session_id,submission_id,name,address,phone,payload_hash,created_at,status) VALUES(?,?,?,?,?,?,?,?,?)')
          .run(id, session, data.submissionId, data.name, data.address, data.phone, fingerprint, now(), 'registered');
        const insert = db.prepare('INSERT INTO photos VALUES(?,?,?,?)');
        for (const photo of data.photos) insert.run(randomUUID(), id, photo.type, photo.bytes);
        return { request: present(owned(session, id)), created: true };
      });
    },
    request(session, id) { return present(owned(session, id)); },
    photo(session, requestId, photoId) {
      owned(session, requestId);
      const photo = db.prepare('SELECT type,body FROM photos WHERE request_id=? AND id=?').get(requestId, photoId);
      if (!photo) throw new InputError('Imagem não encontrada.', 404);
      return photo;
    },
    selectDentist(session, id, dentistId) {
      if (!dentists.some(item => item.id === dentistId && item.active)) throw new InputError('Referência de teste inválida.');
      return transaction(() => {
        const request = owned(session, id);
        if (request.status === 'reviewed') throw new InputError('Esta solicitação já foi avaliada.', 409);
        db.prepare('UPDATE requests SET dentist_id=?,status=? WHERE id=?').run(dentistId, 'selected', id);
        return present(owned(session, id));
      });
    },
    review(session, id, input) {
      if (!input || !Number.isInteger(input.dentistRating) || input.dentistRating < 1 || input.dentistRating > 5 ||
          !Number.isInteger(input.appRating) || input.appRating < 1 || input.appRating > 5) throw new InputError('As duas notas devem estar entre 1 e 5.');
      if ([input.dentistComment,input.appComment].some(value => value != null && (typeof value !== 'string' || value.length > 1000))) throw new InputError('Use comentários de até 1000 caracteres.');
      return transaction(() => {
        const request = owned(session, id);
        if (!request.dentist_id) throw new InputError('Selecione uma referência de teste antes de avaliar.', 409);
        const previous = db.prepare('SELECT * FROM reviews WHERE request_id=?').get(id);
        if (previous) {
          if(previous.dentist_rating!==input.dentistRating || previous.app_rating!==input.appRating || previous.dentist_comment!==clean(input.dentistComment,1000) || previous.app_comment!==clean(input.appComment,1000)) throw new InputError('Uma avaliação diferente já foi registrada.',409);
          return { saved: true, duplicate: true };
        }
        db.prepare('INSERT INTO reviews VALUES(?,?,?,?,?,?,?)').run(id, request.dentist_id, input.dentistRating, input.appRating,
          clean(input.dentistComment,1000), clean(input.appComment,1000), now());
        db.prepare('UPDATE requests SET status=? WHERE id=?').run('reviewed',id);
        return { saved: true, duplicate: false };
      });
    },
    close() { db.close(); },
  };
}
