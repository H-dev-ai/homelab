#!/usr/bin/env bash
set -euo pipefail

cd $(dirname "$(readlink -f "$0")")

log()  { echo -e "\033[32m[deploy]\033[0m $*"; }
fail() { echo -e "\033[31m[deploy][失败]\033[0m $*" >&2; exit 1; }

log "检查依赖..."

command -v docker >/dev/null || fail "未安装docker"
docker info >/dev/null 2>&1 || fail "docker 不可用(服务未启动或当前用户不在 docker 组)"
docker compose version >/dev/null || fail "缺少 docker compose 插件" 
command -v git >/dev/null || fail "未安装git"
[ -f compose.yaml ] || fail "当前目录缺少 compose.yaml"

if git remote | grep -q .;then
	log "拉取最新配置"
	git pull --ff-only || fail "git pull 失败,请手动处理冲突后重试"
else
	log "未配置远程仓库,跳过 git pull"
fi

log "启动容器"
docker compose up -d || fail "docker compose 启动失败"

wait_health(){
	local name=$1 timeout=${2:-90} elapsed=0 status
	log "等待${name}健康"
	while [ ${elapsed} -lt $timeout ];do
		status=$(docker inspect ${name} --format {{.State.Health.Status}} 2>/dev/null || echo missing)
		case "$status" in
			healthy) log "${name} 已就绪 ${elapsed}s";return 0 ;;
			unhealthy) docker logs --tail 20 "$name"; fail "${name} 健康检查失败,日志见上" ;;
		esac
		sleep 5;elapsed=$((elapsed+5))
	done
	docker logs --tail 20 "$name"
	fail "${name} 在 ${timeout}s 内未就绪(当前状态: ${status})"	
}

wait_health vaultwarden

wait_health openlist

# ---------- 5. 端到端验证 ----------
curl -kf -s -o /dev/null --resolve vault.home.arpa:8443:127.0.0.1 \
    https://vault.home.arpa:8443/api/config \
    || fail "Caddy → Vaultwarden 链路不通"


curl -f -s -o /dev/null http://127.0.0.1:5244/ping \
    || fail "OpenList 端口无响应"

log "部署完成,全部服务健康 ✓"
