<script lang="ts">
  interface Props {
    active: boolean;
  }

  let { active }: Props = $props();
</script>

<div
  class="pointer-events-none fixed inset-x-0 top-0 z-40 bg-black transition-transform duration-500 ease-out"
  style="height: 11vh; transform: translateY({active ? '0%' : '-100%'});"
></div>
<div
  class="pointer-events-none fixed inset-x-0 bottom-0 z-40 bg-black transition-transform duration-500 ease-out"
  style="height: 11vh; transform: translateY({active ? '0%' : '100%'});"
></div>
