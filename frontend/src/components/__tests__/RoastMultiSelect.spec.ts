import { afterEach, describe, expect, it } from 'vitest'
import { mount, type VueWrapper } from '@vue/test-utils'

import RoastMultiSelect from '../RoastMultiSelect.vue'

describe('RoastMultiSelect', () => {
  let wrapper: VueWrapper | undefined
  afterEach(() => wrapper?.unmount())

  function mountOpen() {
    wrapper = mount(RoastMultiSelect, {
      props: { modelValue: [] },
      attachTo: document.body,
    })
    const details = wrapper.find('details').element as HTMLDetailsElement
    details.open = true
    return { wrapper, details }
  }

  it('選択がないときは「指定なし」、選ぶと表示名を並べる', async () => {
    wrapper = mount(RoastMultiSelect, { props: { modelValue: ['g:medium', 'l:city'] } })
    expect(wrapper.find('summary').text()).toBe('中煎り, シティ')
    await wrapper.setProps({ modelValue: [] })
    expect(wrapper.find('summary').text()).toBe('指定なし')
  })

  it('パネル内で Esc を押すと閉じ、フォーカスを summary に戻す', async () => {
    const { wrapper, details } = mountOpen()
    const checkbox = wrapper.find('input[type="checkbox"]')
    ;(checkbox.element as HTMLInputElement).focus()
    await checkbox.trigger('keydown', { key: 'Escape' })
    expect(details.open).toBe(false)
    expect(document.activeElement).toBe(wrapper.find('summary').element)
  })

  it('外側をクリックすると閉じる', () => {
    const { details } = mountOpen()
    document.body.click()
    expect(details.open).toBe(false)
  })
})
