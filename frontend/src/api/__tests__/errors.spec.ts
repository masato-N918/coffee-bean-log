import { afterEach, describe, expect, it, vi } from 'vitest'

import { createBean, fetchBeans } from '../beans'
import { NetworkError, apiError, apiFetch, describeValidationErrors } from '../errors'
import type { BeanInput } from '@/types/bean'

function response(status: number, json: () => Promise<unknown>): Response {
  return { ok: status < 400, status, json } as Response
}

describe('apiFetch', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('サーバーにつながらないときは日本語のメッセージの NetworkError を投げる', async () => {
    vi.stubGlobal('fetch', vi.fn().mockRejectedValue(new TypeError('Failed to fetch')))
    const promise = apiFetch('/api/beans')
    await expect(promise).rejects.toBeInstanceOf(NetworkError)
    await expect(promise).rejects.toThrow('サーバーに接続できませんでした')
  })

  it('API の関数からも NetworkError が届く（画面に英語のメッセージが出ない）', async () => {
    vi.stubGlobal('fetch', vi.fn().mockRejectedValue(new TypeError('Failed to fetch')))
    await expect(fetchBeans()).rejects.toBeInstanceOf(NetworkError)
  })
})

describe('describeValidationErrors', () => {
  it('項目名を日本語にする（Pydantic の英語のメッセージは使わない）', () => {
    const detail = [
      { loc: ['body', 'weight_g'], msg: 'Input should be less than or equal to 10000' },
      { loc: ['body', 'name'], msg: 'String should have at least 1 character' },
    ]
    expect(describeValidationErrors(detail)).toBe(
      '内容量の値が正しくありません、豆の名前の値が正しくありません',
    )
  })

  it('バックエンドの独自チェックのメッセージは、接頭辞を外してそのまま使う', () => {
    const detail = [
      { loc: ['body'], msg: 'Value error, 豆の量は数値と単位をセットで入力してください' },
    ]
    expect(describeValidationErrors(detail)).toBe('豆の量は数値と単位をセットで入力してください')
  })

  it('知らない項目は「入力内容」とし、同じメッセージはまとめる', () => {
    const detail = [
      { loc: ['body', 'unknown'], msg: 'x' },
      { loc: ['query', 'other'], msg: 'y' },
    ]
    expect(describeValidationErrors(detail)).toBe('入力内容の値が正しくありません')
  })

  it('配列でない・空のときは null', () => {
    expect(describeValidationErrors('Not Found')).toBeNull()
    expect(describeValidationErrors([])).toBeNull()
    expect(describeValidationErrors(undefined)).toBeNull()
  })
})

describe('apiError', () => {
  it('422 は原因の項目を添える', async () => {
    const res = response(422, () =>
      Promise.resolve({ detail: [{ loc: ['body', 'price'], msg: 'Input should be ...' }] }),
    )
    const error = await apiError(res, '豆を保存できませんでした')
    expect(error.message).toBe('豆を保存できませんでした（価格の値が正しくありません）')
  })

  it('422 でも本文が JSON でなければステータスコードを添える', async () => {
    const res = response(422, () => Promise.reject(new SyntaxError('Unexpected token')))
    const error = await apiError(res, '豆を保存できませんでした')
    expect(error.message).toBe('豆を保存できませんでした（422）')
  })

  it('422 以外はステータスコードを添える（英語の detail は出さない）', async () => {
    const res = response(500, () => Promise.resolve({ detail: 'Internal Server Error' }))
    const error = await apiError(res, '豆の一覧を取得できませんでした')
    expect(error.message).toBe('豆の一覧を取得できませんでした（500）')
  })
})

describe('保存の失敗（422）', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('createBean は原因の項目を添えたメッセージで投げる', async () => {
    const body = { detail: [{ loc: ['body', 'rating'], msg: 'Input should be ...' }] }
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(response(422, () => Promise.resolve(body))))
    const input = { name: '豆' } as BeanInput
    await expect(createBean(input)).rejects.toThrow(
      '豆を保存できませんでした（評価の値が正しくありません）',
    )
  })
})
