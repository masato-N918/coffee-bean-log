/** API が 404 を返したとき（指定した豆・抽出記録が見つからない） */
export class NotFoundError extends Error {
  constructor(message: string) {
    super(message)
    this.name = 'NotFoundError'
  }
}

/** サーバーにつながらなかったとき（オフライン・サーバー停止など） */
export class NetworkError extends Error {
  constructor() {
    super('サーバーに接続できませんでした。通信環境を確認して、もう一度お試しください')
    this.name = 'NetworkError'
  }
}

/**
 * fetch を呼ぶ。サーバーに届かなかったときは、fetch が投げる英語の TypeError（Failed to fetch）を
 * 日本語のメッセージの NetworkError に置き換える
 */
export async function apiFetch(...args: Parameters<typeof fetch>): Promise<Response> {
  try {
    return await fetch(...args)
  } catch {
    throw new NetworkError()
  }
}

/** 入力チェックのエラー（422）で返る項目名の表示名 */
const FIELD_LABELS: Record<string, string> = {
  name: '豆の名前',
  shop: '購入店',
  origin: '産地',
  roast_group: '焙煎度',
  roast_level: '焙煎度',
  process: '精製方法',
  purchased_on: '購入日',
  weight_g: '内容量',
  price: '価格',
  rating: '評価',
  memo: 'メモ',
  brewed_on: '抽出日',
  method: '抽出方法',
  temperature: 'ホット / アイス',
  dose_amount: '豆の量',
  dose_unit: '豆の量の単位',
  water_amount: '湯量',
  water_unit: '湯量の単位',
  equipment: '器具・マシン名',
  grind_size: '挽き目',
  water_temp_c: '湯温',
  brew_time_sec: '抽出時間',
  taste_memo: '味のメモ',
}

interface ValidationErrorItem {
  loc?: (string | number)[]
  msg?: string
}

// バックエンドの独自チェック（model_validator の ValueError）は、メッセージがこの接頭辞付きで返る
const VALUE_ERROR_PREFIX = 'Value error, '

/**
 * 422 の detail（FastAPI の入力チェックのエラー一覧）を、日本語の説明にする。
 * Pydantic の標準メッセージは英語なので使わず、項目名だけを日本語で出す。
 * バックエンドが日本語で書いた独自チェックのメッセージはそのまま使う
 */
export function describeValidationErrors(detail: unknown): string | null {
  if (!Array.isArray(detail) || detail.length === 0) return null
  const messages = (detail as ValidationErrorItem[]).map((item) => {
    if (item.msg?.startsWith(VALUE_ERROR_PREFIX)) return item.msg.slice(VALUE_ERROR_PREFIX.length)
    const field = item.loc?.[item.loc.length - 1]
    const label = typeof field === 'string' ? FIELD_LABELS[field] : undefined
    return `${label ?? '入力内容'}の値が正しくありません`
  })
  return [...new Set(messages)].join('、')
}

/**
 * 失敗したレスポンスから、画面に出すエラーを作る。
 * 422 は原因の項目を、それ以外はステータスコードを添える
 */
export async function apiError(res: Response, message: string): Promise<Error> {
  if (res.status === 422) {
    try {
      const body: unknown = await res.json()
      const detail = describeValidationErrors((body as { detail?: unknown } | null)?.detail)
      if (detail) return new Error(`${message}（${detail}）`)
    } catch {
      // JSON でなければステータスコードだけを出す
    }
  }
  return new Error(`${message}（${res.status}）`)
}
