#!/usr/bin/env bash                                                                                                               
                                                                                                                                  
set -euo pipefail                                                                                                                 
                                                                                                                                  
# ============================================================                                                                    
# Измените значения в этом блоке перед запуском скрипта.                                                                          
# ============================================================                                                                    
                                                                                                                                  
KEY_NAME="id_new-computer-server"                                                                                                 
KEY_COMMENT="eagle@new-computer -> server"                                                                                        
                                                                                                                                  
HOST_ALIAS="server"                                                                                                               
HOST_NAME="example.com"                                                                                                           
HOST_PORT="22"                                                                                                                    
REMOTE_USER="eagle"                                                                                                               
PROXY_JUMP=""                    # Например: masterhost                                                                           
                                                                                                                                  
COPY_KEY="false"                 # true — выполнить ssh-copy-id                                                                   
ADD_KEY_TO_AGENT="true"          # true — добавить ключ на 8 часов                                                                
USE_EXISTING_KEY="false"         # true — использовать существующий ключ                                                          
REPLACE_EXISTING_CONFIG="true"   # true — перезаписать существующий конфиг                                                        
                                                                                                                                  
# Оставьте пустым, чтобы ssh-keygen запросил passphrase безопасно.                                                                
# Не рекомендуется хранить passphrase непосредственно в этом файле. 
KEY_PASSPHRASE=""                                                                                                                 
                                                                                                                                  
# ============================================================                                                                    
# Скрипт ниже обычно менять не требуется.                                                                                         
# ============================================================                                                                    
                                                                                                                                  
SSH_DIR="$HOME/.ssh"                                                                                                              
CONF_DIR="$SSH_DIR/conf.d"                                                                                                        
KEY_PATH="$SSH_DIR/$KEY_NAME"                                                                                                     
HOST_CONF="$CONF_DIR/$HOST_ALIAS.conf"                                                                                            
                                                                                                                                  
require_value() {                                                                                                                 
    local name="$1"                                                                                                               
    local value="$2"                                                                                                              
    if [[ -z "$value" ]]; then                                                                                                    
        printf 'Ошибка: переменная %s не заполнена.\n' "$name" >&2                                                                
        exit 1                                                                                                                    
    fi                                                                                                                            
}                                                                                                                                 
                                                                                                                                  
require_value HOST_ALIAS "$HOST_ALIAS"                                                                                            
require_value HOST_NAME "$HOST_NAME"   
equire_value HOST_PORT "$HOST_PORT"                                                                                              
require_value REMOTE_USER "$REMOTE_USER"                                                                                          
                                                                                                                                  
mkdir -p "$SSH_DIR" "$CONF_DIR"                                                                                                   
                                                                                                                                  
if [[ -e "$KEY_PATH" || -e "$KEY_PATH.pub" ]]; then                                                                               
    if [[ "$USE_EXISTING_KEY" != "true" ]]; then                                                                                  
        printf 'Ошибка: ключ уже существует: %s\n' "$KEY_PATH" >&2                                                                
        printf 'Установите USE_EXISTING_KEY="true" или измените KEY_NAME.\n' >&2                                                  
        exit 1                                                                                                                    
    fi                                                                                                                            
else                                                                                                                              
    if [[ -n "$KEY_PASSPHRASE" ]]; then                                                                                           
        ssh-keygen -t ed25519 -f "$KEY_PATH" -N "$KEY_PASSPHRASE" -C "$KEY_COMMENT"                                               
    else                                                                                                                          
        ssh-keygen -t ed25519 -f "$KEY_PATH" -C "$KEY_COMMENT"                                                                    
    fi                                                                                                                            
fi                                                                                                                                
                                                                                                                                  
touch "$SSH_DIR/config"
if ! grep -Fqx 'Include ~/.ssh/conf.d/*.conf' "$SSH_DIR/config"; then                                                             
    {                                                                                                                             
        printf '%s\n' '# Подключение модульных конфигов'                                                                          
        printf '%s\n' 'Include ~/.ssh/conf.d/*.conf'                                                                              
        printf '\n'                                                                                                               
    } >> "$SSH_DIR/config"                                                                                                        
fi                                                                                                                                
                                                                                                                                  
if [[ -e "$HOST_CONF" && "$REPLACE_EXISTING_CONFIG" != "true" ]]; then                                                            
    printf 'Ошибка: конфиг уже существует: %s\n' "$HOST_CONF" >&2                                                                 
    printf 'Установите REPLACE_EXISTING_CONFIG="true" или измените HOST_ALIAS.\n' >&2                                             
    exit 1                                                                                                                        
fi                                                                                                                                
                                                                                                                                  
{                                                                                                                                 
    printf 'Host %s\n' "$HOST_ALIAS"                                                                                              
    printf '    HostName %s\n' "$HOST_NAME"                                                                                       
    printf '    Port %s\n' "$HOST_PORT"                                                                                           
    printf '    User %s\n' "$REMOTE_USER"                                                                                         
    printf '    IdentityFile %s\n' "$KEY_PATH"                                                                                    
    if [[ -n "$PROXY_JUMP" ]]; then                                                                                               
        printf '    ProxyJump %s\n' "$PROXY_JUMP"                                                                                 
    fi                                    
} > "$HOST_CONF"                                                                                                                  
                                                                                                                                  
chown -R "$USER:$USER" "$SSH_DIR"                                                                                                 
chmod 700 "$SSH_DIR" "$CONF_DIR"                                                                                                  
chmod 600 "$SSH_DIR/config" "$HOST_CONF" "$KEY_PATH"                                                                              
chmod 644 "$KEY_PATH.pub"                                                                                                         
                                                                                                                                  
if [[ "$COPY_KEY" == "true" ]]; then                                                                                              
    COPY_ARGS=(-i "$KEY_PATH.pub")                                                                                                
    if [[ "$HOST_PORT" != "22" ]]; then                                                                                           
        COPY_ARGS+=(-p "$HOST_PORT")                                                                                              
    fi                                                                                                                            
    if [[ -n "$PROXY_JUMP" ]]; then                                                                                               
        COPY_ARGS+=(-o "ProxyJump=$PROXY_JUMP")                                                                                   
    fi                                                                                                                            
    ssh-copy-id "${COPY_ARGS[@]}" "$REMOTE_USER@$HOST_NAME"                                                                       
fi                                                                                                                                
                                                                                                                                  
if [[ "$ADD_KEY_TO_AGENT" == "true" ]]; then                                                                                      
    ssh-add -t 8h "$KEY_PATH" || printf '%s\n' 'Не удалось добавить ключ в агент; выполните ssh-add -t 8h вручную.' >&2           
fi                                                                                                                                
                                                                                                                                  
printf 'Готово. Подключение к серверу: ssh %s\n' "$HOST_ALIAS" 
