-- Taking part of an Outstanding item: "Ice ×3", I'll bring 1.
--
-- Only items whose quantity is a plain number can be split. Taking k of n leaves the
-- Outstanding item at n − k and gives the taker k (added to an unchecked item of theirs
-- with the same name and day, if they have one). Taking all of it is the same as
-- take_item. Sending a share back to Outstanding merges it into what's left there.

create function public._qty(p_quantity text) returns int
language sql immutable as $$
  select case when p_quantity ~ '^\s*\d{1,4}\s*$' then btrim(p_quantity)::int end
$$;

revoke execute on function public._qty(text) from public, anon, authenticated;

create function public.take_item_part(p_item uuid, p_count int, p_token text default null) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_item items%rowtype;
  v_me uuid;
  v_total int;
  v_mine uuid;
begin
  -- Lock the row so two people taking from it at once go one after the other.
  select * into v_item from items where id = p_item for update;
  if not found then
    raise exception 'not_found';
  end if;
  v_me := _require_me(v_item.event_id, p_token);
  if v_item.assigned_to is not null then
    raise exception 'item_taken';
  end if;

  v_total := _qty(v_item.quantity);
  if p_count is null or p_count < 1 or (v_total is not null and p_count > v_total) then
    raise exception 'not_enough_left';
  end if;

  -- Whole thing (or a quantity that isn't a number): just take it.
  if v_total is null or p_count = v_total then
    update items set assigned_to = v_me where id = p_item;
    return;
  end if;

  update items set quantity = (v_total - p_count)::text where id = p_item;

  select id into v_mine
  from items
  where event_id = v_item.event_id
    and assigned_to = v_me
    and not is_checked
    and lower(btrim(name)) = lower(btrim(v_item.name))
    and day is not distinct from v_item.day
    and _qty(quantity) is not null
  order by position
  limit 1
  for update;

  if v_mine is not null then
    update items set quantity = (_qty(quantity) + p_count)::text where id = v_mine;
  else
    insert into items (event_id, name, quantity, note, day, assigned_to, created_by)
    values (v_item.event_id, v_item.name, p_count::text, v_item.note, v_item.day, v_me, v_item.created_by);
  end if;
end $$;

-- assign_item, now merging a share sent back to Outstanding into what's left there.
create or replace function public.assign_item(p_item uuid, p_assign_to uuid, p_token text default null) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_item items%rowtype;
  v_rest uuid;
begin
  select * into v_item from items where id = p_item;
  if not found then
    raise exception 'not_found';
  end if;
  perform _require_me(v_item.event_id, p_token);
  perform _require_person_in_event(p_assign_to, v_item.event_id);

  if p_assign_to is null and v_item.assigned_to is not null and _qty(v_item.quantity) is not null then
    select id into v_rest
    from items
    where event_id = v_item.event_id
      and assigned_to is null
      and id <> p_item
      and lower(btrim(name)) = lower(btrim(v_item.name))
      and day is not distinct from v_item.day
      and _qty(quantity) is not null
    order by position
    limit 1
    for update;

    if v_rest is not null then
      update items set quantity = (_qty(quantity) + _qty(v_item.quantity))::text where id = v_rest;
      delete from items where id = p_item;
      return;
    end if;
  end if;

  update items set assigned_to = p_assign_to where id = p_item;
end $$;

revoke execute on function public.take_item_part(uuid, int, text) from public;
grant execute on function public.take_item_part(uuid, int, text) to anon, authenticated;
