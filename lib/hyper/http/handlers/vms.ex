defmodule Hyper.Http.Handlers.Vms do
  @moduledoc """
    Handlers for Vm routes. Returns `{status, body}`
  """

  # Handlers are not suppose to touch conn

  import Hyper.Http.Api, only: [error: 2]

  @type result :: {pos_integer(), map()}

  def list_vms(params) do
    page_size =
      case Map.get(params, "page_size", "10") |> Integer.parse() do
        {size, ""} -> size
        _ -> 0
      end

    page_token = Map.get(params, "page_token", "")

    case Hyper.Http.Server.list_vms(page_size, page_token) do
      {:ok, vm_ids, next_token} -> {200, %{vms: vm_ids, next_page_token: next_token}}

      {:error, bad_page_token} ->
        {400, error("Unavailable VMs", "Could not fetch VMs. Bad page token #{bad_page_token}")}
    end
  end

  def create_vm(payload) do

    # remove this
    Enum.each(payload, fn {key, value} ->
      IO.puts("#{key}: #{value}")
    end)

    case Hyper.Http.Server.create_vm(payload) do
      {:created, vm_id, _node_id, ipv6} ->
        {201, %{
          status: "created",
          vm_id: vm_id,
          ip_address: ipv6
        }}

      {:error, :machine_unreachable} ->
        {503, error("Machine Unreachable", "The Machine for VM creation is unreachable")}
    end
  end

  def get_vm(id) do
    case Hyper.Http.Server.get_vm(id) do
      :not_found ->  {404, error("Not Found", "Machine with id #{id} not found")}
      {:found, vm} -> {200, %{status: "Found", vm: vm}}
    end
  end

  def fork_vm(id) do
    case Hyper.Http.Server.fork_vm(id) do
      {:forked, vm} -> {200, %{status: "Forked", vm: vm}}

      {:error, :machine_unreachable} -> {500, error("Machine Unreachable", "The Machine for VM forking is unreachable")}
    end
  end

  def stop_vm(id) do
    case Hyper.Http.Server.stop_vm(id) do
      :ok -> {200, %{status: "Machine stopped"}}

      {:error, :not_found} ->
        {404, error("Not Found", "Machine with #{id} not found")}

      # regarding the new patch in the earlier release , what happens if
      {:error, :unreachable} ->
        {500, error("Machine Unreachable", "Machine with #{id} for VM forking is unreachable")}
    end
  end

  def set_firewall(conn, id) do
    get_firewall = Map.get(conn.body_params, "firewall")

    case Hyper.Http.Server.set_firewall(id, get_firewall) do
      :ok -> {200, %{status: "Firewall set"}}

      {:error, :not_found} ->
        {404, error("Not Found", "Machine with #{id} not found")}

      {:error, :unreachable} ->
        {500, error("Machine Unreachable", "Machine with #{id} for setting firewall  is unreachable")}

      {:error, _} -> {500, error("", %{status: "Could not set firewall, try again later"})}
    end
  end

  def usage(id) do
    case Hyper.Http.Server.get_vm_usage(id) do
      :not_found ->
         {404, error("Not Found", "Machine with #{id} not found")}

      {:ok, vm_usage} ->
        {200, %{vm_usage: vm_usage}}
    end
  end

  def exec(get_argv, get_opts, id) do

    case Hyper.Http.Server.exec_vm(id, get_argv, get_opts) do
      {:stderr, stderr, code} ->
        {200, %{
          status: "stderr",
          output: stderr,
          exit_code: code
        }}

      {:stdout, stdout, code} ->
        {200, %{
          status: "stdout",
          output: stdout,
          exit_code: code
        }}

      {:error, _} ->
        {503,
          error("Not Found", "Could not execute request on Machine with #{id}, Please try again later")}
    end
  end


end
