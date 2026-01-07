import os, json, uuid, logging
from flask import Flask, render_template, request, redirect, url_for
from azure.cosmos import CosmosClient
from opencensus.ext.azure.trace_exporter import AzureExporter
from opencensus.ext.flask.flask_middleware import FlaskMiddleware
from opencensus.trace.samplers import ProbabilitySampler
from opencensus.ext.azure.log_exporter import AzureLogHandler

app = Flask(__name__)

# --- CONFIGURARE TELEMETRIE ---
# Preluam connection string-ul setat de Terraform
app_insights_connection_string = os.environ.get("APPLICATIONINSIGHTS_CONNECTION_STRING")

if app_insights_connection_string:
    # 1. Configurare Middleware pentru REQUESTS (Cerința 2)
    middleware = FlaskMiddleware(
        app,
        exporter=AzureExporter(connection_string=app_insights_connection_string),
        sampler=ProbabilitySampler(rate=1.0),
    )

    # 2. Configurare Logger pentru LOGS (Cerința 3)
    logger = logging.getLogger(__name__)
    logger.addHandler(AzureLogHandler(connection_string=app_insights_connection_string))
    logger.setLevel(logging.INFO)
else:
    print("WARN: Nu am găsit Application Insights Connection String.")
    logger = logging.getLogger(__name__) # Fallback logger local

# Configurația rămâne globală, dar conexiunea nu se face încă
COSMOS_ENDPOINT = os.environ.get("COSMOS_ENDPOINT")
COSMOS_KEY = os.environ.get("COSMOS_KEY")
DATABASE_NAME = "WebAppDB"
CONTAINER_NAME = "Items"
LOCAL_STORE = "local_store.json"

def load_local_items():
    if not os.path.exists(LOCAL_STORE):
        return []
    with open(LOCAL_STORE, "r", encoding="utf-8") as f:
        try:
            return json.load(f)
        except:
            return []

def save_local_item(text):
    items = load_local_items()
    items.append({"id": str(uuid.uuid4()), "text": text})
    with open(LOCAL_STORE, "w", encoding="utf-8") as f:
        json.dump(items, f, ensure_ascii=False, indent=2)

def get_container():
    """
    Funcție helper care încearcă să se conecteze la Cosmos DB doar când este nevoie.
    Returnează None dacă variabilele lipsesc sau conexiunea eșuează.
    """
    if not COSMOS_ENDPOINT or not COSMOS_KEY:
        return None
    
    try:
        # Încercăm conectarea. Dacă firewall-ul blochează, va da eroare aici,
        # dar nu va opri toată aplicația să pornească.
        client = CosmosClient(COSMOS_ENDPOINT, COSMOS_KEY)
        database = client.get_database_client(DATABASE_NAME)
        container = database.get_container_client(CONTAINER_NAME)
        return container
    except Exception as e:
        print(f"Eroare conectare Cosmos DB: {e}")
        return None

@app.route('/health', methods=['GET'])
def health():
    # Simplu check, returnează 200 OK
    # Acest request va fi prins automat de Middleware-ul App Insights
    return "Healthy", 200
@app.route('/', methods=['GET', 'POST'])
def index():
    # Inițializăm conexiunea aici, în interiorul request-ului
    container = get_container()

    if request.method == 'POST':
        new_item_text = request.form.get('item')
        if not new_item_text:
            logger.warning("Incercare de adaugare item gol.")  # Log warning
            # Nu facem redirect, rămânem aici sau afișăm eroare (simplificat)

        elif new_item_text.lower() == "error":
            logger.error("Userul a introdus un input invalid: 'error'")  # Log Error in AI
            return "Input Invalid: Cuvantul 'error' nu este permis", 400

        else:
            # Succes
            if container:
                try:
                    new_item = {'id': str(uuid.uuid4()), 'text': new_item_text}
                    container.create_item(body=new_item)
                    logger.info(f"Item adaugat cu succes in CosmosDB: {new_item_text}")  # Log Success
                except Exception as e:
                    logger.error(f"Eroare la scriere in DB: {e}")
                    save_local_item(new_item_text)
            else:
                save_local_item(new_item_text)
                logger.info(f"Item adaugat local: {new_item_text}")

        return redirect(url_for('index'))

    ikey = "CheieIndisponibila"
    if app_insights_connection_string:
        try:
            # Extragem doar cheia din string-ul lung pentru JS
            ikey = app_insights_connection_string.split(';')[0].split('=')[1]
        except:
            pass

    if container:
        try:
            all_items = list(container.read_all_items(max_item_count=100))
        except:
            all_items = load_local_items()
    else:
        all_items = load_local_items()

    return render_template('index.html', items=all_items, connection_string=app_insights_connection_string)

if __name__ == '__main__':
    app.run(debug=True)