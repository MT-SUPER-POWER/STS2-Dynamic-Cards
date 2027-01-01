/*
 * Steamworks UGC 原生接口封装（供 scripts/workshop-publish.mts 引用，不直接运行）。
 *
 * 仅支持 Windows x64 与 x64 版 Node.js，通过 koffi 加载本机游戏目录中的 steam_api64.dll 调用
 * SteamAPI_ISteamUGC_v020 与 SteamAPI_ISteamUtils_v010（可用 STS2_STEAM_API 覆盖，并兼容 dist/steam_api64.dll）。
 *
 * 导出 publishUpdates({ appId, itemId, updates, onCreated })：
 * - itemId 为 0n 时先调用 CreateItem 并在确认后立即触发 onCreated 持久化条目 ID
 * - 逐批提交内容、分支范围、中英文文案、封面、标签与可见性，轮询进度（超时 10 分钟）
 * - 超时或中断时切勿盲目重复创建，请先在 Steam 创意工坊页面核对结果
 */

import {existsSync, readFileSync} from 'node:fs';
import {dirname, join} from 'node:path';
import {setTimeout as delay} from 'node:timers/promises';
import {fileURLToPath} from 'node:url';

export interface WorkshopUpdate {
  language?: 'schinese' | 'english';
  title?: string;
  description?: string;
  contentPath?: string;
  contentVersion?: string;
  gameBranches?: [string, string];
  previewPath?: string;
  tags?: string[];
  visibility?: number;
  changeNote?: string;
}

export interface PublishPlan {
  appId: number;
  itemId: bigint;
  updates: WorkshopUpdate[];
  onCreated?: (id: bigint) => Promise<void>;
}

interface SubmitResult {
  result: number;
  needsAgreement: boolean;
  itemId: bigint | number | string;
}

type KoffiModule = typeof import('koffi')['default'];

interface SteamworksApi {
  init: (errorMessage: Buffer) => number;
  shutdown: () => void;
  runCallbacks: () => void;
  getUgc: () => unknown;
  getUtils: () => unknown;
  getAppId: (utils: unknown) => number;
  createItem: (ugc: unknown, appId: number, type: number) => bigint | number;
  startUpdate: (ugc: unknown, appId: number, itemId: bigint) => bigint | number;
  setContent: (ugc: unknown, handle: bigint, contentPath: string) => boolean;
  setRequiredGameVersions: (
    ugc: unknown,
    handle: bigint,
    minBranch: string,
    maxBranch: string,
  ) => boolean;
  setLanguage: (ugc: unknown, handle: bigint, language: string) => boolean;
  setTitle: (ugc: unknown, handle: bigint, title: string) => boolean;
  setDescription: (ugc: unknown, handle: bigint, description: string) => boolean;
  setPreview: (ugc: unknown, handle: bigint, previewPath: string) => boolean;
  setTags: (
    ugc: unknown,
    handle: bigint,
    tagList: {strings: string[]; count: number},
    allowAdminTags: boolean,
  ) => boolean;
  setVisibility: (ugc: unknown, handle: bigint, visibility: number) => boolean;
  submitUpdate: (ugc: unknown, handle: bigint, changeNote: string | null) => bigint | number;
  getProgress: (ugc: unknown, handle: bigint, bytesDone: bigint[], bytesTotal: bigint[]) => number;
  isCallComplete: (utils: unknown, call: bigint, failed: boolean[]) => boolean;
  getCallResult: (
    utils: unknown,
    call: bigint,
    result: Buffer,
    size: number,
    callback: number,
    failed: boolean[],
  ) => boolean;
  getCallFailure: (utils: unknown, call: bigint) => number;
  readSubmitResult: (utils: unknown, call: bigint) => SubmitResult;
}

const defaultRepoRoot = fileURLToPath(new URL('..', import.meta.url));
const invalidUpdateHandle = 0xffffffffffffffffn;
const submitItemUpdateCallback = 3404;
const submitTimeoutMs = 10 * 60 * 1000;
const progressLabels = ['等待 Steam', '准备配置', '准备内容', '上传内容', '上传预览图', '提交更新'];
const resultLabels: Record<number, string> = {
  8: '参数无效，请检查标题、介绍、标签和预览图',
  9: '找不到创意工坊条目或上传文件',
  15: '访问被拒绝，请确认 Steam 账号有权更新此条目',
  16: 'Steam 响应超时，请先在创意工坊页面核对结果',
  20: 'Steam 服务暂不可用',
  24: '当前 Steam 账号权限不足',
  25: '达到 Steam 限额',
};

function readBuildProp(repoRoot: string, name: string): string | undefined {
  const file = join(repoRoot, 'Directory.Build.props');
  if (!existsSync(file)) return undefined;
  const xml = readFileSync(file, 'utf8').replace(/<!--[\s\S]*?-->/g, '');
  const value = xml
    .match(new RegExp(`<${name}>([^<]*)</${name}>`))?.[1]
    .trim()
    .replaceAll('&amp;', '&');
  return value || undefined;
}

export function resolveSteamLibraryPath(options?: {
  env?: NodeJS.ProcessEnv;
  repoRoot?: string;
}): string {
  const env = options?.env ?? process.env;
  const repoRoot = options?.repoRoot ?? defaultRepoRoot;

  const explicit = env.STS2_STEAM_API?.trim();
  if (explicit) {
    if (!existsSync(explicit)) {
      throw new Error(`STS2_STEAM_API 指向的文件不存在：${explicit}`);
    }
    return explicit;
  }

  const sts2Roots: string[] = [];
  const envPath = env.STS2_PATH?.trim();
  if (envPath) sts2Roots.push(envPath);
  const propPath = readBuildProp(repoRoot, 'Sts2Path');
  if (propPath) sts2Roots.push(propPath);
  const pckPath = env.STS2_GAME_PCK?.trim();
  if (pckPath) sts2Roots.push(dirname(pckPath));

  const candidates: string[] = [];
  for (const root of sts2Roots) {
    candidates.push(join(root, 'data_sts2_windows_x86_64', 'steam_api64.dll'));
    candidates.push(join(root, 'steam_api64.dll'));
  }
  candidates.push(join(repoRoot, 'dist', 'steam_api64.dll'));

  for (const candidate of candidates) {
    if (existsSync(candidate)) return candidate;
  }

  throw new Error(
    '未找到 steam_api64.dll。请在 Directory.Build.props 中配置 <Sts2Path> 指向游戏目录，或通过环境变量 STS2_STEAM_API 指定路径。',
  );
}

function bindSteamworks(koffi: KoffiModule): SteamworksApi {
  const library = koffi.load(resolveSteamLibraryPath());
  // These types and interface versions match the Windows x64 Steamworks DLL in the game installation.
  const tagList = koffi.struct({strings: 'const char **', count: 'int32_t'});
  const submitResult = koffi.struct({
    result: 'int32_t',
    needsAgreement: 'bool',
    itemId: 'uint64_t',
  });
  const ugc = (name: string, result: string, parameters: unknown[]) =>
    library.func(`SteamAPI_ISteamUGC_${name}`, result, ['void *', ...(parameters as string[])]);
  return {
    init: library.func('int SteamAPI_InitFlat(void *errorMessage)'),
    shutdown: library.func('void SteamAPI_Shutdown()'),
    runCallbacks: library.func('void SteamAPI_RunCallbacks()'),
    getUgc: library.func('void *SteamAPI_SteamUGC_v020()'),
    getUtils: library.func('void *SteamAPI_SteamUtils_v010()'),
    getAppId: library.func('uint32_t SteamAPI_ISteamUtils_GetAppID(void *utils)'),
    createItem: ugc('CreateItem', 'uint64_t', ['uint32_t', 'int32_t']),
    startUpdate: ugc('StartItemUpdate', 'uint64_t', ['uint32_t', 'uint64_t']),
    setContent: ugc('SetItemContent', 'bool', ['uint64_t', 'str']),
    setRequiredGameVersions: ugc('SetRequiredGameVersions', 'bool', ['uint64_t', 'str', 'str']),
    setLanguage: ugc('SetItemUpdateLanguage', 'bool', ['uint64_t', 'str']),
    setTitle: ugc('SetItemTitle', 'bool', ['uint64_t', 'str']),
    setDescription: ugc('SetItemDescription', 'bool', ['uint64_t', 'str']),
    setPreview: ugc('SetItemPreview', 'bool', ['uint64_t', 'str']),
    setTags: ugc('SetItemTags', 'bool', ['uint64_t', koffi.pointer(tagList), 'bool']),
    setVisibility: ugc('SetItemVisibility', 'bool', ['uint64_t', 'int32_t']),
    submitUpdate: ugc('SubmitItemUpdate', 'uint64_t', ['uint64_t', 'str']),
    getProgress: ugc('GetItemUpdateProgress', 'int32_t', [
      'uint64_t',
      koffi.out('uint64_t *'),
      koffi.out('uint64_t *'),
    ]),
    isCallComplete: library.func(
      'bool SteamAPI_ISteamUtils_IsAPICallCompleted(void *utils, uint64_t call, _Out_ bool *failed)',
    ),
    getCallResult: library.func(
      'bool SteamAPI_ISteamUtils_GetAPICallResult(void *utils, uint64_t call, void *result, int size, int callback, _Out_ bool *failed)',
    ),
    getCallFailure: library.func(
      'int SteamAPI_ISteamUtils_GetAPICallFailureReason(void *utils, uint64_t call)',
    ),
    readSubmitResult(utils: unknown, call: bigint): SubmitResult {
      const buffer = Buffer.alloc(koffi.sizeof(submitResult));
      const failed = [false];
      if (
        !this.getCallResult(utils, call, buffer, buffer.length, submitItemUpdateCallback, failed) ||
        failed[0]
      ) {
        throw new Error(
          `无法读取 Steam 提交结果（API 错误 ${this.getCallFailure(utils, call)}）。`,
        );
      }
      return koffi.decode(buffer, submitResult) as SubmitResult;
    },
  };
}

function applyUpdate(
  api: SteamworksApi,
  ugc: unknown,
  handle: bigint,
  update: WorkshopUpdate,
): void {
  function set<TArgs extends unknown[]>(
    label: string,
    setter: (ugcHandle: unknown, updateHandle: bigint, ...args: TArgs) => boolean,
    ...args: TArgs
  ): void {
    if (!setter(ugc, handle, ...args)) {
      throw new Error(`Steam 拒绝设置${label}，本次更新未提交。`);
    }
  }

  if (update.contentPath !== undefined) set('内容目录', api.setContent, update.contentPath);
  if (update.gameBranches !== undefined)
    set('游戏分支范围', api.setRequiredGameVersions, ...update.gameBranches);
  if (update.language !== undefined) set('文案语言', api.setLanguage, update.language);
  if (update.title !== undefined) set('标题', api.setTitle, update.title);
  if (update.description !== undefined) set('介绍', api.setDescription, update.description);
  if (update.previewPath !== undefined) set('预览图', api.setPreview, update.previewPath);
  if (update.visibility !== undefined) set('可见性', api.setVisibility, update.visibility);
  if (update.tags !== undefined) {
    set('标签', api.setTags, {strings: update.tags, count: update.tags.length}, false);
  }
}

async function waitForResult(
  api: SteamworksApi,
  ugc: unknown,
  utils: unknown,
  updateHandle: bigint,
  call: bigint,
): Promise<SubmitResult> {
  const deadline = performance.now() + submitTimeoutMs;
  const failed = [false];
  const bytesDone = [0n];
  const bytesTotal = [0n];
  let lastProgress: string | undefined;

  while (true) {
    api.runCallbacks();
    if (api.isCallComplete(utils, call, failed)) {
      if (failed[0]) {
        throw new Error(
          `Steam 未确认提交结果（API 错误 ${api.getCallFailure(utils, call)}），请先在创意工坊页面核对结果。`,
        );
      }
      return api.readSubmitResult(utils, call);
    }
    if (performance.now() >= deadline) {
      throw new Error('等待 Steam 确认超过 10 分钟，请先在创意工坊页面核对结果。');
    }

    const status = api.getProgress(ugc, updateHandle, bytesDone, bytesTotal);
    const total = BigInt(bytesTotal[0]);
    const percent = total > 0n ? ` ${(BigInt(bytesDone[0]) * 100n) / total}%` : '';
    const progress = `${progressLabels[status] ?? `状态 ${status}`}${percent}`;
    if (progress !== lastProgress) {
      console.log(`[Steam] ${progress}`);
      lastProgress = progress;
    }
    await delay(500);
  }
}

export async function publishUpdates({
  appId,
  itemId,
  updates,
  onCreated,
}: PublishPlan): Promise<bigint> {
  if (process.platform !== 'win32' || process.arch !== 'x64') {
    throw new Error('Steam 上传需要 Windows x64 和 x64 版 Node.js。');
  }
  const {default: koffi} = await import('koffi');
  const previousAppId = process.env.SteamAppId;
  const confirmed: string[] = [];
  let shutdown: (() => void) | undefined;
  process.env.SteamAppId = String(appId);

  try {
    const api = bindSteamworks(koffi);
    const steamError = Buffer.alloc(1024);
    const initResult = api.init(steamError);
    if (initResult !== 0) {
      const details = steamError.toString('utf8').split('\0')[0];
      throw new Error(
        `无法初始化 Steam（${initResult}）。请先运行并登录 Steam 客户端。${details ? ` ${details}` : ''}`,
      );
    }
    shutdown = api.shutdown;

    const ugc = api.getUgc();
    const utils = api.getUtils();
    if (!ugc || !utils || api.getAppId(utils) !== appId) {
      throw new Error(`无法访问应用 ${appId} 的 Steam Workshop 接口。`);
    }

    if (itemId === 0n) {
      if (!onCreated) throw new Error('No Workshop item configured');
      const call = BigInt(api.createItem(ugc, appId, 0));
      const failed = [false];
      const deadline = performance.now() + 60000;
      while (call && performance.now() < deadline) {
        api.runCallbacks();
        if (api.isCallComplete(utils, call, failed)) break;
        await delay(250);
      }
      // Steamworks CreateItemResult_t, Windows x64 (callback 3403).
      const response = Buffer.alloc(24);
      if (
        !call ||
        failed[0] ||
        !api.getCallResult(utils, call, response, response.length, 3403, failed) ||
        failed[0]
      )
        throw new Error('CreateItem unconfirmed. Check your Workshop before retrying.');
      itemId = response.readBigUInt64LE(8);
      if (response.readInt32LE(0) !== 1 || !itemId)
        throw new Error('CreateItem EResult ' + response.readInt32LE(0));
      console.log('Created Workshop item', String(itemId));
      await onCreated(itemId);
      if (response[16])
        throw new Error('Accept the Steam Workshop legal agreement, then update this item.');
    }
    for (const update of updates) {
      const label = update.language ?? (update.contentPath ? '模组内容' : '预览图');
      console.log(`[Steam] 提交 ${label}`);
      const handle = BigInt(api.startUpdate(ugc, appId, itemId));
      if (handle === invalidUpdateHandle || handle === 0n) {
        throw new Error(`无法为创意工坊条目 ${itemId} 开始更新。`);
      }
      applyUpdate(api, ugc, handle, update);
      const call = BigInt(api.submitUpdate(ugc, handle, update.changeNote ?? null));
      if (call === 0n) throw new Error('Steam 未返回提交确认句柄，请先核对创意工坊页面。');

      const result = await waitForResult(api, ugc, utils, handle, call);
      if (result.result !== 1) {
        const reason = resultLabels[result.result];
        throw new Error(
          `Steam 提交失败（EResult ${result.result}）${reason ? `，${reason}` : ''}。`,
        );
      }
      if (BigInt(result.itemId) !== itemId) {
        throw new Error(`Steam 返回的条目 ${result.itemId} 与目标 ${itemId} 不一致。`);
      }
      confirmed.push(label);
      console.log(`[Steam] 已确认 ${label}`);
      if (result.needsAgreement) {
        throw new Error(
          '需要先在 Steam 接受创意工坊协议。https://steamcommunity.com/sharedfiles/workshoplegalagreement',
        );
      }
    }
    return itemId;
  } catch (error: unknown) {
    if (confirmed.length > 0) {
      const message = error instanceof Error ? error.message : String(error);
      throw new Error(
        `Steam 已确认 ${confirmed.length}/${updates.length} 批更新（${confirmed.join('、')}）。${message}`,
        {
          cause: error,
        },
      );
    }
    throw error;
  } finally {
    try {
      shutdown?.();
    } finally {
      if (previousAppId === undefined) delete process.env.SteamAppId;
      else process.env.SteamAppId = previousAppId;
    }
  }
}
